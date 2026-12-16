import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@MainActor
private final class PasteSession {
    typealias Focus = FocusResult<AXUIElement>

    let board = NSPasteboard.withUniqueName()
    let pane = AXUIElementCreateApplication(getpid())
    let window = AXUIElementCreateSystemWide()
    var host = EditorProcess.Host.terminal
    var reads = 0
    var events = 0
    var onRead: ((Int) -> Focus?)?
    lazy var service = TextInsertionService(
        board: board, post: { [unowned self] _, _ in events += 1 },
        foreground: { [unowned self] in
            reads += 1
            return onRead?(reads) ?? focus()
        })

    func focus(
        element: AXUIElement? = nil, container: AXUIElement? = nil, location: Int? = nil,
        pid: pid_t = getpid(), canReplaceSelection: Bool = false
    ) -> Focus {
        let state = FieldState(
            pid: pid, role: host == .terminal ? kAXTextAreaRole : kAXTextFieldRole,
            subrole: nil, selection: location.map { CFRange(location: $0, length: 0) }, protected: false,
            host: host, rangeOmitted: location == nil)
        return .found(
            FocusedEditor(
                element: element ?? pane, window: container ?? window, state: state,
                canReplaceSelection: canReplaceSelection))
    }

    func send(_ text: String) -> InsertionResult {
        service.deliver(text, to: service.capture(), allowPaste: true) { _ in
            Issue.record("An abandoned transfer must never post a delayed reply")
        }
    }
}

@Test @MainActor func explicitReportCopyCannotInterruptAnInFlightPaste() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let service = session.service
    try #require(session.board.setString("Before", forType: .string))
    try #require(session.send("Single line") == .pastePosted)
    let generation = session.board.changeCount
    #expect(throws: ClipboardLease.Failure.busy) { try service.copy("Editor report") }
    #expect(service.pasteInFlight)
    #expect(session.board.changeCount == generation)
    #expect(session.board.string(forType: .string) == "Single line")
    try service.restore()
    #expect(session.board.string(forType: .string) == "Before")
    try service.copy("Editor report")
    #expect(session.board.string(forType: .string) == "Editor report")
    #expect(session.events == 2)
}

@Test @MainActor func previewUsesOnlyTheCapturedDestinationAndNeverActivatesAnEditor() {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    session.host = .spotlight
    let target = session.service.capture()
    session.host = .terminal
    #expect(target.plan(allowPaste: true) == .paste("Spotlight"))
    #expect(!target.isTerminalPane)
    #expect(target.plan(allowPaste: false) == .copyOnly)
    #expect(session.reads == 1)
    #expect(session.events == 0)
    for destination in [
        TextInsertionService.Destination.manual, .unavailable(.changed), .unavailable(.accessibility)
    ] {
        #expect(destination.plan(allowPaste: true) == .copyOnly)
        #expect(!destination.isTerminalPane)
        #expect(destination.plan(allowPaste: false) == .copyOnly)
    }
    #expect(TextInsertionService.Destination.secure.plan(allowPaste: true) == .blocked)
    #expect(!TextInsertionService.Destination.secure.isTerminalPane)
}

@Test @MainActor func missingApplicationNameKeepsTheCapturedActionWithoutReadingFocusAgain() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let unassigned = pid_t.max
    try #require(NSRunningApplication(processIdentifier: unassigned) == nil)
    let pane = session.focus(location: 0, pid: unassigned, canReplaceSelection: true)
    session.host = .editor
    let editor = session.focus(location: 0, pid: unassigned, canReplaceSelection: true)
    session.onRead = { $0 == 1 ? pane : editor }
    let terminal = session.service.capture()
    let document = session.service.capture()
    #expect(terminal.isTerminalPane)
    #expect(!document.isTerminalPane)
    #expect(terminal.plan(allowPaste: true) == .paste(nil))
    #expect(terminal.plan(allowPaste: false) == .copyOnly)
    #expect(document.plan(allowPaste: false) == .insert(nil))
    #expect(session.reads == 2)
    #expect(session.events == 0)
    #expect(session.board.string(forType: .string) == nil)
}

@Test @MainActor func multilineAndControlInputNeverReachesTheClipboardOrKeyboard() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("keep", forType: .string))
    let version = session.board.changeCount
    let forbidden = ["\r", "\n", "\r\n", "\t", "\0", "\u{1B}", "\u{7F}", "\u{85}", "\u{2028}", "\u{2029}"]
    for host in [EditorProcess.Host.terminal, .spotlight] {
        session.host = host
        for text in [""] + forbidden.map({ "one" + $0 + "two" }) {
            #expect(
                session.send(text)
                    == .manual("Terminal and Spotlight input needs one line without control characters."))
        }
    }
    #expect(session.events == 0)
    #expect(session.board.changeCount == version)
    #expect(session.board.string(forType: .string) == "keep")
    let editor = FieldState(pid: 10, role: kAXTextAreaRole, subrole: nil, selection: CFRange(), protected: false)
    #expect(!editor.rejectsInput("first\nsecond"))
}

@Test @MainActor func changedPanesAndLostPermissionsAbortAtEitherPasteCheck() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("original", forType: .string))
    let changed = InsertionResult.manual("The destination changed. Copy your text when ready.")
    let cases: [(PasteSession.Focus, InsertionResult)] = [
        (session.focus(element: session.window), changed),
        (session.focus(container: session.pane), changed),
        (session.focus(location: 1), changed),
        (.unavailable(.accessibility), .accessRequired),
        (.secure, .blocked),
        (.unverifiedSecureInput(.signalChanged), .blocked)
    ]
    for read in [2, 3] {
        for (focus, expected) in cases {
            session.reads = 0
            session.onRead = { $0 == read ? focus : nil }
            #expect(session.send("Sample") == expected)
            #expect(session.board.string(forType: .string) == "original")
            #expect(session.events == 0)
        }
    }
}

@Test @MainActor func secureInputTransitionsStopPasteBeforeAndAfterPreparingTheClipboard() {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("original", forType: .string))
    let plain = session.focus()
    let guarded = PasteSession.Focus.checkingSecureInput({ true }, inspect: { _ in plain })
    guard case .found(let field) = guarded else {
        Issue.record("A verified terminal that omits the range should remain eligible")
        return
    }
    #expect(field.secureInputActive)
    for (initial, change) in [(plain, guarded), (guarded, plain)] {
        for step in [2, 3] {
            session.reads = 0
            session.onRead = { $0 < step ? initial : change }
            #expect(session.send("Do not paste") == .blocked)
            #expect(session.reads == step)
            #expect(session.events == 0)
            #expect(!session.service.pasteInFlight)
            #expect(session.board.string(forType: .string) == "original")
        }
    }
}

@Test @MainActor func unresolvedSecureInputCannotBecomeManualCopyOrPretendToBeAPasswordField() {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let service = session.service
    let version = session.board.changeCount
    session.onRead = { _ in .unverifiedSecureInput(.signalChanged) }
    let check = service.editorStatus(allowPaste: true, includingApplication: true)
    #expect(check == .unverifiedSecureInput)
    #expect(check.message.contains("macOS Secure Input"))
    #expect(check.message.contains("Check Editor"))
    #expect(!check.message.contains("secure fields"))
    let blocked = service.capture()
    #expect(blocked.recordingBlock == check)
    #expect(blocked.checkingApplication(unchanged: false).recordingBlock == check)
    #expect(TextInsertionService.Destination.secure.checkingApplication(unchanged: false).recordingBlock == .secure)
    #expect(blocked.plan(allowPaste: true) == .blocked)
    #expect(session.send("discard") == .blocked)
    #expect(TextInsertionService.manualResult(when: blocked) == .blocked)
    #expect(TextInsertionService.manualResult(for: blocked, when: .manual) == .blocked)
    let pane = session.focus()
    session.onRead = { _ in .checkingSecureInput({ true }, inspect: { _ in pane }) }
    let target = service.capture()
    #expect(target.recordingBlock == nil)
    #expect(target.checkingApplication(unchanged: true).isTerminalPane)
    #expect(target.checkingApplication(unchanged: false).recordingBlock == .unverifiedSecureInput)
    #expect(TextInsertionService.manualResult(when: target) == .blocked)
    session.onRead = nil
    let changed = service.capture().checkingApplication(unchanged: false)
    guard case .unavailable(.changed) = changed else {
        Issue.record("Ordinary focus changes should still allow manual copy")
        return
    }
    #expect(session.events == 0)
    #expect(session.board.changeCount == version)
}

@Test @MainActor func anotherClipboardOwnerStopsCommandVAndKeepsItsCopy() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("original", forType: .string))
    session.onRead = { [board = session.board] count in
        if count == 3 {
            #expect(board.string(forType: .string) == "Sample")
            board.clearContents()
            #expect(board.setString("newer", forType: .string))
        }
        return nil
    }
    let result = session.send("Sample")
    #expect(result == .manual("The clipboard changed before paste. Copy the text when ready."))
    #expect(session.board.string(forType: .string) == "newer")
    #expect(session.events == 0)
}

@Test(.timeLimit(.minutes(1))) @MainActor func pasteConfirmationFollowsRestorationAndCaretMovement() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("before", forType: .string))
    let before = session.focus(location: 0)
    let after = session.focus(location: 5)
    session.onRead = { $0 == 4 ? after : before }
    let (stream, response) = AsyncStream.makeStream(of: Bool.self)
    let service = session.service
    let result = service.deliver(
        "Swift", to: service.capture(), allowPaste: true,
        confirmedPaste: {
            #expect(!service.pasteInFlight)
            #expect(session.board.string(forType: .string) == "before")
            response.yield(true)
            response.finish()
        },
        report: { issue in
            Issue.record("Unexpected paste issue \(issue)")
            response.finish()
        })
    try #require(result == .pastePosted)
    #expect(service.pasteInFlight)
    var iterator = stream.makeAsyncIterator()
    #expect(await iterator.next() == true)
    #expect(session.events == 2)
}

@Test(.timeLimit(.minutes(1))) @MainActor func lostFocusAfterPostingKeepsCopyWithoutAnotherPaste() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("previous", forType: .string))
    let changed = session.focus(container: session.pane)
    session.onRead = { $0 == 4 ? changed : nil }
    let (issues, continuation) = AsyncStream.makeStream(of: PasteIssue.self)
    let result = session.service.deliver("Single line", to: session.service.capture(), allowPaste: true) { issue in
        continuation.yield(issue)
        continuation.finish()
    }
    try #require(result == .pastePosted)
    var iterator = issues.makeAsyncIterator()
    let issue = await iterator.next()
    #expect(issue == .unconfirmed)
    #expect(session.events == 2)
    #expect(session.board.string(forType: .string) == "previous")
}

@Test(.timeLimit(.minutes(1))) @MainActor func terminalRedrawAfterPasteIsNotAnEditorFailure() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("previous", forType: .string))
    let original = session.focus(location: 40)
    let cases: [(PasteSession.Focus, PasteIssue)] = [
        (session.focus(location: 3), .checkPaste),
        (session.focus(location: 80), .checkPaste),
        (session.focus(), .checkPaste),
        (session.focus(element: session.window, location: 3), .unconfirmed),
        (session.focus(location: 3, pid: pid_t.max), .unconfirmed),
        (.unavailable(.focus), .unconfirmed)
    ]
    for (after, expected) in cases {
        session.reads = 0
        session.events = 0
        session.onRead = { $0 == 4 ? after : original }
        let (issues, continuation) = AsyncStream.makeStream(of: PasteIssue.self)
        let service = session.service
        let result = service.deliver(
            "Проверь Swift", to: service.capture(), allowPaste: true,
            confirmedPaste: {
                Issue.record("A terminal redraw cannot confirm insertion")
                continuation.finish()
            },
            report: { issue in
                continuation.yield(issue)
                continuation.finish()
            })
        try #require(result == .pastePosted)
        var iterator = issues.makeAsyncIterator()
        let issue = await iterator.next()
        #expect(issue == expected)
        #expect(session.events == 2)
        #expect(!service.pasteInFlight)
        #expect(session.board.string(forType: .string) == "previous")
    }
}

@Test(.timeLimit(.minutes(1)), arguments: ["password", "uncertain", "changed"])
@MainActor func secureFocusAfterPasteForgoesRecovery(_ reason: String) async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("before", forType: .string))
    let (reads, completion) = AsyncStream.makeStream(of: Int.self)
    let pane = session.focus()
    session.onRead = { count in
        guard count == 4 else { return nil }
        completion.yield(count)
        completion.finish()
        switch reason {
        case "password": return .secure
        case "uncertain": return .unverifiedSecureInput(.signalChanged)
        default: return .checkingSecureInput({ true }, inspect: { _ in pane })
        }
    }
    let service = session.service
    let result = service.deliver(
        "Single line", to: service.capture(), allowPaste: true,
        confirmedPaste: { Issue.record("Secure focus cannot confirm a paste") },
        report: { issue in Issue.record("Unexpected recovery for secure focus: \(issue)") })
    try #require(result == .pastePosted)
    var iterator = reads.makeAsyncIterator()
    #expect(await iterator.next() == 4)
    #expect(!service.pasteInFlight)
    #expect(session.events == 2)
    #expect(session.board.string(forType: .string) == "before")
}

@Test(.timeLimit(.minutes(1))) @MainActor func anUnobservablePasteAsksForOneCheckAfterRestoration() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    #expect(session.board.setString("previous", forType: .string))
    for (host, caret) in [(EditorProcess.Host.terminal, 0), (.terminal, nil), (.spotlight, nil)] {
        session.host = host
        let field = session.focus(location: caret)
        session.onRead = { _ in field }
        session.events = 0
        session.reads = 0
        let service = session.service
        let (issues, continuation) = AsyncStream.makeStream(of: PasteIssue.self)
        let result = service.deliver("Проверь Swift", to: service.capture(), allowPaste: true) { issue in
            continuation.yield(issue)
            continuation.finish()
        }
        try #require(result == .pastePosted)
        #expect(session.board.string(forType: .string) == "Проверь Swift")
        var iterator = issues.makeAsyncIterator()
        let issue = await iterator.next()
        #expect(issue == .checkPaste)
        #expect(session.events == 2)
        #expect(session.board.string(forType: .string) == "previous")
    }
}
