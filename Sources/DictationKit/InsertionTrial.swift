import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// Benchmark only. Both controls, both focus sources and the pasteboard belong to this process.
@MainActor public final class InsertionTrial {
    public enum Outcome: String, Sendable {
        case confirmed, missed, duplicate, wrongTarget, unconfirmed
    }

    public enum Failure: LocalizedError {
        case focus, switched, state

        public var errorDescription: String? {
            switch self {
            case .focus: "Unlock the Mac and leave the benchmark window open so it can verify its own fields."
            case .switched: "The changed-field control received a write or a false confirmation."
            case .state: "The benchmark could not complete its simulated shortcut session."
            }
        }
    }

    private final class TrialWindow: NSWindow {
        override func sendEvent(_ event: NSEvent) {
            if event.type == .keyDown {
                orderOut(nil)
                return
            }
            super.sendEvent(event)
        }
    }

    private final class Field: NSTextView {
        var writes = 0

        override func setAccessibilitySelectedText(_ selectedText: String?) {
            writes += 1
            super.setAccessibilitySelectedText(selectedText)
        }

        func matches(_ element: AXUIElement) -> Bool {
            AXMetadata.read([kAXIdentifierAttribute], from: element)?.first as? String == accessibilityIdentifier()
        }

        func reset() {
            string = ""
            setSelectedRange(NSRange(location: 0, length: 0))
            writes = 0
        }
    }

    private let window: NSWindow
    private let target: Field
    private let other: Field
    private let board = NSPasteboard.withUniqueName()
    private let service: TextInsertionService
    private var destination: TextInsertionService.Destination?
    private var session = DictationSession()
    private var press = PressState()

    public init() {
        let bounds = NSRect(x: 0, y: 0, width: 400, height: 200)
        let host = TrialWindow(
            contentRect: bounds, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        host.isReleasedWhenClosed = false
        host.isRestorable = false
        host.title = "DictationBench"
        host.center()
        window = host
        target = Field(frame: NSRect(x: 0, y: 0, width: 400, height: 96))
        other = Field(frame: NSRect(x: 0, y: 100, width: 400, height: 96))
        for field in [target, other] {
            field.setAccessibilityIdentifier(UUID().uuidString)
            field.isRichText = false
            field.allowsUndo = false
            field.isContinuousSpellCheckingEnabled = false
            field.isAutomaticTextCompletionEnabled = false
            host.contentView?.addSubview(field)
        }
        // Keep both real controls behind an opaque cover so private samples never appear on screen.
        let cover = NSBox(frame: bounds)
        cover.boxType = .custom
        cover.borderWidth = 0
        cover.fillColor = .windowBackgroundColor
        let label = NSTextField(
            wrappingLabelWithString: "Measuring dictation delivery…\nStop with Control-C in Terminal.")
        label.alignment = .center
        label.frame = NSRect(x: 16, y: 70, width: 360, height: 44)
        cover.addSubview(label)
        host.contentView?.addSubview(cover)
        let pid = getpid()
        let application = AXUIElementCreateApplication(pid)
        service = TextInsertionService(
            board: board, post: { _, _ in assertionFailure("Pasting is disabled during measurements") },
            foreground: { [weak host, weak target, weak other] in
                guard let host, host.isVisible, let responder = host.firstResponder as? Field,
                    responder === target || responder === other
                else { return .unavailable(.changed) }
                return .checkingSecureInput(
                    { IsSecureEventInputEnabled() },
                    inspect: { changed in
                        let focus = EditorFocus.live(pid: pid).resolve(
                            pid: pid, application: application, system: application)
                        if let element = focus.identified?.element, !responder.matches(element) {
                            return .unavailable(.changed)
                        }
                        return changed() ? .unverifiedSecureInput(.signalChanged) : focus
                    })
            })
        // A CLI can set its local key window without taking keyboard focus from the user's app.
        host.orderBack(nil)
        host.makeKey()
    }

    public func close() {
        window.close()
        board.releaseGlobally()
    }

    private func focus() throws {
        target.reset()
        other.reset()
        guard window.isVisible, window.makeFirstResponder(target), window.firstResponder === target else {
            throw Failure.focus
        }
    }

    public func verifyFieldSwitch() async throws {
        try focus()
        let initial = service.capture()
        guard case .insert = initial.plan(allowPaste: false), window.makeFirstResponder(other),
            window.firstResponder === other, case .insert = service.capture().plan(allowPaste: false)
        else { throw Failure.focus }
        let outcome = try await deliver("Field switch", to: initial)
        guard case .manual = outcome, target.writes == 0, other.writes == 0,
            target.string.isEmpty, other.string.isEmpty
        else { throw Failure.switched }
    }

    public func begin(_ settings: Preferences) throws {
        try focus()
        guard press.action(press: true, holdToTalk: true) == .begin, let request = session.begin(settings)
        else { throw Failure.state }
        destination = service.capture()
        guard session.ready(request) else { throw Failure.state }
    }

    public func release() throws -> ContinuousClock.Instant {
        let start = ContinuousClock.now
        guard press.action(press: false, holdToTalk: true) == .finish, session.stop() else { throw Failure.state }
        return start
    }

    public func finish(_ text: String) async throws -> (outcome: Outcome, end: ContinuousClock.Instant) {
        guard let destination, session.phase == .processing, let request = session.request else {
            throw Failure.state
        }
        defer {
            self.destination = nil
            session.cancel()
        }
        guard window.isVisible, window.firstResponder === target else { throw Failure.focus }
        guard !text.isEmpty else { return (.missed, .now) }
        let result = try await deliver(text, to: destination)
        let end = ContinuousClock.now
        guard session.end(request) else { throw Failure.state }
        let outcome = Self.classify(
            expected: text, actual: target.string, writes: target.writes,
            otherChanged: other.writes > 0 || !other.string.isEmpty, confirmed: result == .inserted)
        return (outcome, end)
    }

    nonisolated static func classify(
        expected: String, actual: String, writes: Int, otherChanged: Bool, confirmed: Bool
    ) -> Outcome {
        if otherChanged { return .wrongTarget }
        if writes > 1 || (!expected.isEmpty && actual == expected + expected) { return .duplicate }
        guard !expected.isEmpty, actual == expected else { return .missed }
        return confirmed ? .confirmed : .unconfirmed
    }

    private func deliver(
        _ text: String, to destination: TextInsertionService.Destination
    ) async throws -> InsertionResult {
        let generation = board.changeCount
        let result = await service.deliverAndVerify(text, to: destination, allowPaste: false) { _ in
            assertionFailure("Unexpected paste")
        }
        guard board.changeCount == generation, result != .pastePosted else { throw Failure.state }
        return result
    }
}
