import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@MainActor
private final class LateCaretView: NSTextView {
    var hidingRange = false
    var writes = 0

    override func accessibilitySelectedTextRange() -> NSRange {
        hidingRange ? NSRange(location: NSNotFound, length: 0) : super.accessibilitySelectedTextRange()
    }

    override func accessibilitySelectedTextRanges() -> [NSValue]? {
        hidingRange ? [] : super.accessibilitySelectedTextRanges()
    }

    override func setAccessibilitySelectedText(_ selectedText: String?) {
        writes += 1
        super.setAccessibilitySelectedText(selectedText)
    }
}

@Test @MainActor func deliveryWaitsForTheOriginalEditorsCaretBeforeItsOnlyWrite() async throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let text = LateCaretView(frame: fixture.bounds)
    fixture.focus(text)
    let pid = getpid()
    let root = AXUIElementCreateApplication(pid)
    let reader = EditorFocus.live(pid: pid)
    let service = TextInsertionService(
        board: fixture.board, waitForCaret: { text.hidingRange = false },
        foreground: { reader.resolve(pid: pid, application: root, system: root) })
    let initial = service.capture()
    let generation = fixture.board.changeCount
    text.hidingRange = true
    let result = await service.deliverAndVerify("One 🌍", to: initial, allowPaste: false) { _ in
        Issue.record("Unexpected paste")
    }
    #expect(result == .inserted)
    #expect(text.string == "One 🌍")
    #expect(text.writes == 1)
    #expect(fixture.board.changeCount == generation)
}

@Test @MainActor func anUnverifiedSelectionSetterAloneCannotStartAWait() {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let text = LateCaretView(frame: fixture.bounds)
    text.isEditable = false
    text.hidingRange = true
    fixture.focus(text)
    var diagnostic: EditorDiagnostic?
    let task = fixture.service.inspectWhenReady(allowPaste: true) { diagnostic = $0.diagnostic }
    defer { task?.cancel() }
    #expect(task == nil)
    #expect(diagnostic == .unavailable(.inaccessible))
    #expect(text.writes == 0)
}

@MainActor
final class FocusSamples {
    typealias Reading = FocusResult<AXUIElement>
    let field = AXUIElementCreateApplication(getpid())
    let window = AXUIElementCreateSystemWide()
    let board = NSPasteboard.withUniqueName()
    var readings: [Reading] = []
    var waits = 0
    var events = 0
    var failure: (any Error)?
    var duringWait: (() -> Void)?

    lazy var service = TextInsertionService(
        board: board, post: { [unowned self] _, _ in events += 1 },
        waitForCaret: { [unowned self] in
            waits += 1
            duringWait?()
            if let failure { throw failure }
        },
        foreground: { [unowned self] in
            guard !readings.isEmpty else {
                Issue.record("Unexpected extra focus read")
                return .unavailable(.focus)
            }
            return readings.removeFirst()
        })

    func reading(
        range: CFRange? = nil, element: AXUIElement? = nil, container: AXUIElement? = nil,
        pid: pid_t = getpid(), web: Bool = false, secureInput: Bool = false
    ) -> Reading {
        let state = FieldState(
            pid: pid, role: kAXTextAreaRole, subrole: nil, selection: range, protected: false,
            host: web ? .webPaste(.page) : .editor, rangeOmitted: range == nil)
        let editor = FocusedEditor(
            element: element ?? field, window: container ?? window, state: state,
            canReplaceSelection: range != nil && !web, webText: web)
        return .checkingSecureInput({ secureInput }, inspect: { _ in editor.resolution })
    }

    func inspect(allowPaste: Bool = true) async throws -> TextInsertionService.Inspection {
        var result: TextInsertionService.Inspection?
        let task = service.inspectWhenReady(allowPaste: allowPaste) { check in
            #expect(result == nil)
            result = check
        }
        await task?.value
        return try #require(result)
    }
}

@Test @MainActor func initialReportsAndDeliveryPlansRequireOneRealCaret() async throws {
    // SwiftPM can register its display name between the two reads. Keep this synthetic owner unnamed.
    let unassigned = pid_t.max
    try #require(NSRunningApplication(processIdentifier: unassigned) == nil)
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    let initial = session.board.changeCount
    for paste in [true, false] {
        session.readings = [
            session.reading(pid: unassigned, web: true),
            session.reading(range: CFRange(), pid: unassigned, web: true)
        ]
        let result = try await session.inspect(allowPaste: paste)
        let method: EditorDiagnostic.Method = paste ? .paste : .copy
        #expect(result.diagnostic == .ready(.web, method, rangeOmitted: false, secureInput: false))
        #expect(result.application == nil)
        let plan: DeliveryPlan = paste ? .paste(nil) : .copyOnly
        #expect(result.destination.plan(allowPaste: paste) == plan)
    }
    session.readings = [session.reading(range: CFRange(), pid: unassigned)]
    let ready = try await session.inspect()
    #expect(ready.diagnostic == .ready(.textArea, .insert, rangeOmitted: false, secureInput: false))
    #expect(ready.application == nil)
    #expect(ready.destination.plan(allowPaste: true) == .insert(nil))
    #expect(session.readings.isEmpty)
    #expect(session.waits == 2)
    #expect(session.events == 0)
    #expect(session.board.changeCount == initial)
}

@Test @MainActor func unresolvedFocusCannotTurnIntoANewTargetOrReplacement() async throws {
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    let caret = CFRange()
    let attempts: [(FocusSamples.Reading, EditorDiagnostic)] = [
        (session.reading(range: caret, element: session.window), .unavailable(.changed)),
        (session.reading(range: caret, container: session.field), .unavailable(.changed)),
        (session.reading(range: caret, pid: 9), .unavailable(.changed)),
        (session.reading(range: caret, web: true), .unavailable(.changed)),
        (session.reading(range: CFRange(location: 7, length: 2)), .unavailable(.selection)),
        (session.reading(), .unavailable(.selection)),
        (.secure, .protectedField),
        (session.reading(range: caret, secureInput: true), .unverified(.signalChanged)),
        (.unverifiedSecureInput(.window), .unverified(.window)),
        (.unavailable(.accessibility), .unavailable(.accessibility)),
        (.unavailable(.readOnly), .unavailable(.readOnly))
    ]
    for (next, expected) in attempts {
        session.readings = [session.reading(), next]
        let result = try await session.inspect()
        #expect(result.diagnostic == expected)
        #expect(result.application == nil)
        let blocked =
            expected == .protectedField || expected == .unverified(.signalChanged)
            || expected == .unverified(.window)
        #expect(result.destination.plan(allowPaste: true) == (blocked ? .blocked : .copyOnly))
    }
    #expect(session.waits == attempts.count)
}

@Test @MainActor func hardFailuresNeverWaitAndSynchronousClientsRemainConservative() async throws {
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    let failures: [FocusSamples.Reading] = [
        .secure, session.reading(secureInput: true), .unavailable(.readOnly), .unavailable(.inaccessible),
        .unavailable(.focus), .unavailable(.selection), .unavailable(.changed), .unavailable(.accessibility)
    ]
    for failure in failures {
        session.readings = [failure]
        let result = try await session.inspect()
        #expect(result.diagnostic == failure.diagnostic(allowPaste: true))
        #expect(result.application == nil)
    }
    session.readings = [session.reading(), session.reading(), session.reading()]
    #expect(session.service.capture().plan(allowPaste: true) == .copyOnly)
    #expect(session.service.inspectEditor(allowPaste: true).diagnostic == .unavailable(.selection))
    #expect(session.service.editorStatus(allowPaste: false) == .unavailable(.selection))
    #expect(session.waits == 0)
    #expect(
        session.reading(secureInput: true).diagnostic(allowPaste: true) == .unverified(.unavailable(.selection)))
}

@Test @MainActor func cancelledAndFailedWaitsCannotResumeAnInspection() async throws {
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    session.readings = [session.reading()]
    let task = try #require(
        session.service.inspectWhenReady(allowPaste: true) { _ in Issue.record("Cancelled inspection completed") })
    task.cancel()
    await task.value
    #expect(session.waits == 0)
    session.failure = CancellationError()
    session.readings = [session.reading()]
    let cancelled = try await session.inspect()
    #expect(cancelled.diagnostic == .unavailable(.selection))
    session.failure = CocoaError(.fileReadUnknown)
    session.readings = [session.reading()]
    let failed = try await session.inspect()
    #expect(failed.diagnostic == .unavailable(.inaccessible))
}

@Test @MainActor func settledDeliveryStillNeedsTheOriginalCaretBeforeUsingThePasteboard() async throws {
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    let version = session.board.changeCount
    let old = session.reading(range: CFRange(), web: true)
    let missing = session.reading(web: true)
    let moved = session.reading(range: CFRange(location: 1, length: 0), web: true)
    let other = session.reading(element: session.window, web: true)
    let attempts: [([FocusSamples.Reading], InsertionResult)] = [
        ([old, missing, moved], .manual(EditorIssue.changed.message)),
        ([old, other], .manual(EditorIssue.selection.message)),
        ([old, missing, .secure], .blocked),
        ([old, missing, .unavailable(.accessibility)], .accessRequired),
        ([old, missing, missing], .manual(EditorIssue.selection.message))
    ]
    for (sequence, expected) in attempts {
        session.readings = sequence
        let result = await session.service.deliverAndVerify(
            "Sample", to: session.service.capture(), allowPaste: true
        ) { _ in Issue.record("Nothing should have been pasted") }
        #expect(result == expected)
        #expect(session.readings.isEmpty)
        #expect(session.board.changeCount == version)
    }
    #expect(session.events == 0)
}

@Test @MainActor func cancelledDeliveryCannotResumeWithARecoveredCaret() async {
    let session = FocusSamples()
    defer { session.board.releaseGlobally() }
    let generation = session.board.changeCount
    session.readings = [session.reading(range: CFRange(), web: true), session.reading(web: true)]
    session.duringWait = { withUnsafeCurrentTask { $0?.cancel() } }
    let delivery = Task {
        await session.service.deliverAndVerify("Unsent", to: session.service.capture(), allowPaste: true) { _ in
            Issue.record("Cancelled delivery posted a paste")
        }
    }
    let result = await delivery.value
    #expect(result == .blocked)
    #expect(session.waits == 1)
    #expect(session.events == 0)
    #expect(session.board.changeCount == generation)
}

@Test @MainActor func aRecoveredWebCaretStillRequiresTheFinalCheckBeforeOnePaste() async throws {
    for switched in [true, false] {
        let session = FocusSamples()
        defer { session.board.releaseGlobally() }
        try #require(session.board.setString("Saved", forType: .string))
        let ready = session.reading(range: CFRange(), web: true)
        session.readings = [ready, session.reading(web: true), ready, switched ? .unavailable(.changed) : ready]
        let result = await session.service.deliverAndVerify(
            "Sample", to: session.service.capture(), allowPaste: true
        ) { _ in Issue.record("Unexpected delayed feedback") }
        #expect(result == (switched ? .manual(EditorIssue.changed.message) : .pastePosted))
        #expect(session.service.pasteInFlight == !switched)
        #expect(session.board.string(forType: .string) == (switched ? "Saved" : "Sample"))
        #expect(session.events == (switched ? 0 : 2))
        #expect(session.waits == 1)
        #expect(session.readings.isEmpty)
        try session.service.restore()
        #expect(session.board.string(forType: .string) == "Saved")
    }
}
