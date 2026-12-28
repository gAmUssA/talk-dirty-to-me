import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

extension BrowserSamples {
    fileprivate func prepare(
        _ sequence: [FocusSamples.Reading], paste: Bool = true
    ) async throws -> TextInsertionService.Inspection {
        let generation = samples.board.changeCount
        samples.readings = sequence
        var result: TextInsertionService.Inspection?
        let task = service.inspectWhenReady(allowPaste: paste) { check in
            #expect(result == nil)
            result = check
        }
        await task?.value
        #expect(samples.readings.isEmpty)
        #expect(samples.board.changeCount == generation)
        #expect(posted.isEmpty)
        return try #require(result)
    }

    fileprivate func announceField() {
        signal = { [samples] in $0.receive(samples.field) }
    }
}

@Test @MainActor func dictationCanBindAStableWebCaretBeforeRecordingStarts() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    session.announceField()
    let bound = try await session.prepare([.unavailable(.focus), ready, ready])
    #expect(bound.diagnostic == .ready(.web, .paste, rangeOmitted: false, secureInput: false))
    #expect(bound.destination.plan(allowPaste: true) == .paste(bound.application))
    #expect(session.waits == 1 && samples.waits == 1)
    let late = try await session.prepare([.unavailable(.focus), samples.reading(web: true), ready], paste: false)
    #expect(late.diagnostic == .ready(.web, .copy, rangeOmitted: false, secureInput: false))
    #expect(late.destination.plan(allowPaste: false) == .copyOnly)
    #expect(session.waits == 2 && samples.waits == 2)
    let immediate = try await session.prepare([ready])
    #expect(immediate.diagnostic == bound.diagnostic)
    #expect(session.waits == 2 && samples.waits == 2)
}

@Test @MainActor func browserRecordingRejectsConflictingFocusAndNewSelections() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    let other = samples.reading(range: CFRange(), element: samples.window, web: true)
    let range = samples.reading(range: CFRange(location: 1, length: 2), web: true)
    let moved = samples.reading(range: CFRange(location: 2, length: 0), web: true)
    session.announceField()
    let cases: [([FocusSamples.Reading], EditorIssue)] = [
        ([.unavailable(.focus)], .focus), ([.unavailable(.readOnly)], .readOnly),
        ([.unavailable(.accessibility)], .accessibility), ([.unavailable(.inaccessible)], .inaccessible),
        ([samples.reading(range: CFRange())], .focus), ([range], .selection), ([other], .changed),
        ([samples.reading(range: CFRange(), pid: 9, web: true)], .changed),
        ([samples.reading(range: CFRange(), container: samples.field, web: true)], .changed),
        ([ready, moved], .changed), ([ready, other], .changed), ([ready, range], .selection),
        ([ready, .unavailable(.focus)], .focus), ([ready, samples.reading(web: true)], .selection)
    ]
    for (sequence, reason) in cases {
        let check = try await session.prepare([.unavailable(.focus)] + sequence)
        #expect(check.diagnostic == .unavailable(reason))
        #expect(check.destination.plan(allowPaste: true) == .copyOnly)
    }
    #expect(session.waits == cases.count)
}

@Test @MainActor func browserRecordingBlocksLateProtectionEvenWithConflictingSignals() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    session.announceField()
    let protectedReadings: [FocusSamples.Reading] = [
        .secure, .unverifiedSecureInput(.window), samples.reading(range: CFRange(), web: true, secureInput: true)
    ]
    for next in protectedReadings {
        for prior in [[FocusSamples.Reading](), [ready]] {
            let check = try await session.prepare([.unavailable(.focus)] + prior + [next])
            #expect(check.destination.plan(allowPaste: true) == .blocked)
        }
    }
    session.signal = { $0.receive(nil) }
    let protected = try await session.prepare([.unavailable(.focus), .secure])
    #expect(protected.destination.recordingBlock == .secure)
    session.afterWait = { [unowned session] in
        session.sameWindow = false
        session.secureInput = true
    }
    let changed = try await session.prepare([.unavailable(.focus)])
    #expect(changed.destination.recordingBlock == .unverifiedSecureInput)
}

@Test @MainActor func browserRecordingRejectsTabSwitchesActivationAndInterveningInput() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    let first: [FocusSamples.Reading] = [.unavailable(.focus), ready]
    session.signal = {
        $0.receive(samples.window)
        $0.receive(samples.field)
    }
    #expect(try await session.prepare(first).diagnostic == .unavailable(.changed))
    session.announceField()
    session.afterWait = { [unowned session] in session.inputCount += 1 }
    #expect(try await session.prepare(first).diagnostic == .unavailable(.changed))
    session.afterWait = nil
    let duringConfirmation: [() -> Void] = [
        { session.observer?.receive(nil) }, { session.observer?.receive(samples.window) },
        { session.inputCount += 1 }
    ]
    for change in duringConfirmation {
        session.afterCaret = change
        let check = try await session.prepare(first + [ready])
        #expect(check.diagnostic == .unavailable(.changed))
        #expect(check.destination.plan(allowPaste: true) == .copyOnly)
        session.afterCaret = nil
    }
    #expect(samples.waits == duringConfirmation.count)
    session.afterCaret = { [unowned session] in session.sameWindow = false }
    #expect(try await session.prepare(first + [ready, .secure]).diagnostic == .protectedField)
}

@Test @MainActor func browserRecordingChecksProtectionButNeverBindsANewWindow() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    session.afterWait = { [unowned session] in session.sameWindow = false }
    let ready = samples.reading(range: CFRange(), container: samples.field, web: true)
    let cases: [(FocusSamples.Reading, EditorDiagnostic)] = [
        (.secure, .protectedField), (.unverifiedSecureInput(.window), .unverified(.window)),
        (samples.reading(range: CFRange(), secureInput: true), .unverified(.signalChanged)),
        (ready, .unavailable(.changed))
    ]
    for (next, expected) in cases {
        session.sameWindow = true
        let check = try await session.prepare([.unavailable(.focus), next])
        #expect(check.diagnostic == expected)
        #expect(check.application == nil)
    }
}

@Test @MainActor func browserNotificationsRespectTheDeadlineAndRememberConflicts() {
    let field = AXUIElementCreateApplication(getpid())
    let late = BrowserNotifications(deadline: .now.advanced(by: .seconds(-1)))
    defer { late.stop() }
    late.receive(field)
    #expect(late.field == nil && late.changed)
    let onTime = BrowserNotifications(deadline: .now.advanced(by: .seconds(10)))
    defer { onTime.stop() }
    onTime.receive(field)
    #expect(onTime.field == field && !onTime.changed)
    onTime.receive(nil)
    onTime.receive(field)
    #expect(onTime.changed)
}

@Test @MainActor func cancelledBrowserRecordingCannotBindOrAffectTheNextRequest() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    session.announceField()
    let cancel = { withUnsafeCurrentTask { $0?.cancel() } }
    for stage in 0...2 {
        samples.readings = stage == 2 ? [.unavailable(.focus), ready] : [.unavailable(.focus)]
        session.afterWait = stage == 1 ? { cancel() } : nil
        session.afterCaret = stage == 2 ? { cancel() } : nil
        let task = try #require(
            session.service.inspectWhenReady(allowPaste: true) { _ in Issue.record("Bound a cancelled request") })
        if stage == 0 { task.cancel() }
        await task.value
        #expect(task.isCancelled)
        #expect(samples.readings.isEmpty)
        let next = try await session.prepare([ready])
        #expect(next.destination.plan(allowPaste: true) == .paste(next.application))
    }
    #expect(session.waits == 2 && samples.waits == 1)
}

@Test @MainActor func browserDeliveryRecoversOnlyTheOriginalWebCaretAndRechecksBeforePosting() async throws {
    for changedAfterStaging in [true, false] {
        let session = BrowserSamples()
        let samples = session.samples
        defer { samples.board.releaseGlobally() }
        try #require(samples.board.setString("Original", forType: .string))
        let ready = samples.reading(range: CFRange(), web: true)
        session.announceField()
        let check = try await session.prepare([.unavailable(.focus), ready, ready])
        // A timer can recover an already captured field even if the renderer sends no notification.
        session.signal = nil
        samples.readings = [.unavailable(.focus), ready, changedAfterStaging ? .unavailable(.changed) : ready]
        let outcome = await session.service.deliverAndVerify(
            "Sample", to: check.destination, allowPaste: true
        ) { _ in
            Issue.record("Unexpected paste review")
        }
        #expect(outcome == (changedAfterStaging ? .manual(EditorIssue.changed.message) : .pastePosted))
        #expect(session.waits == 2 && samples.waits == 1)
        #expect(samples.readings.isEmpty)
        #expect(session.posted == (changedAfterStaging ? [] : [.keyDown, .keyUp]))
        #expect(samples.board.string(forType: .string) == (changedAfterStaging ? "Original" : "Sample"))
        try session.service.restore()
        #expect(samples.board.string(forType: .string) == "Original")
    }
}

@Test @MainActor func browserDeliveryRejectsADifferentTabRangeOrProtectedFieldWithoutStaging() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    let original = try await session.prepare([ready])
    let other = samples.reading(range: CFRange(), element: samples.window, web: true)
    let moved = samples.reading(range: CFRange(location: 1, length: 0), web: true)
    let changed = InsertionResult.manual(EditorIssue.changed.message)
    let cases: [(FocusSamples.Reading, InsertionResult)] = [
        (other, changed), (moved, changed), (.secure, .blocked),
        (.unverifiedSecureInput(.window), .blocked), (.unavailable(.accessibility), .accessRequired),
        (.unavailable(.focus), .manual(EditorIssue.focus.message))
    ]
    let generation = samples.board.changeCount
    for (next, expected) in cases {
        samples.readings = [.unavailable(.focus), next]
        let result = await session.service.deliverAndVerify(
            "Private", to: original.destination, allowPaste: true
        ) { _ in
            Issue.record("Unexpected paste review")
        }
        #expect(result == expected)
        #expect(samples.readings.isEmpty)
        #expect(samples.board.changeCount == generation)
        #expect(session.posted.isEmpty)
    }
    #expect(session.waits == cases.count)
}

@Test(arguments: [false, true]) @MainActor
func browserDeliveryRejectsAConflictingNotification(duringCaretWait: Bool) async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let ready = samples.reading(range: CFRange(), web: true)
    let original = try await session.prepare([ready])
    let generation = samples.board.changeCount
    if duringCaretWait {
        session.afterCaret = { [unowned session] in session.observer?.receive(samples.window) }
        samples.readings = [.unavailable(.focus), samples.reading(web: true), ready]
    } else {
        session.signal = { $0.receive(samples.window) }
        samples.readings = [.unavailable(.focus), ready]
    }
    let result = await session.service.deliverAndVerify(
        "Sample", to: original.destination, allowPaste: true
    ) { _ in
        Issue.record("Unexpected paste review")
    }
    #expect(result == .manual(EditorIssue.changed.message))
    #expect(session.waits == 1)
    #expect(samples.waits == (duringCaretWait ? 1 : 0))
    #expect(samples.readings.isEmpty)
    #expect(samples.board.changeCount == generation)
    #expect(session.posted.isEmpty)
}

@Test @MainActor func browserDeliveryCannotUpgradeCopyOrSearchForAnUnrelatedWindow() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let initial = samples.board.changeCount
    let missing = FocusSamples.Reading.unavailable(.focus)
    let original = try await session.prepare([missing, missing])
    let ready = samples.reading(range: CFRange(), web: true)
    let otherPID = samples.reading(range: CFRange(), pid: 9, web: true)
    let otherWindow = samples.reading(range: CFRange(), container: samples.field, web: true)
    let selected = samples.reading(range: CFRange(location: 0, length: 1), web: true)
    for destination in [
        original.destination, otherPID.destination, otherWindow.destination, selected.destination,
        samples.reading(range: CFRange()).destination
    ] {
        samples.readings = [destination.plan(allowPaste: true) == .copyOnly ? ready : missing]
        let result = await session.service.deliverAndVerify(
            "Private", to: destination, allowPaste: true
        ) { _ in
            Issue.record("Unexpected paste review")
        }
        #expect(result == .manual(EditorIssue.focus.message))
        #expect(samples.readings.isEmpty)
    }
    #expect(original.destination.plan(allowPaste: true) == .copyOnly)
    #expect(session.waits == 1)
    #expect(samples.board.changeCount == initial)
    #expect(session.posted.isEmpty)
}
