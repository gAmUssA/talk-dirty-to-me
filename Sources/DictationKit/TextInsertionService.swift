import AppKit
import ApplicationServices
import Carbon.HIToolbox

public enum PasteIssue: Equatable, Sendable {
    case clipboard(String)
    case unconfirmed
    case checkPaste
}

public enum InsertionResult: Equatable, Sendable {
    case inserted, pastePosted
    case manual(String)
    case accessRequired
    case blocked
}

public enum DeliveryPlan: Equatable, Sendable {
    case insert(String?)
    case paste(String?)
    case copyOnly
    case blocked
}

struct FieldState: Equatable {
    let pid: pid_t
    let role: String
    let subrole: String?
    let selection: CFRange?
    let protected: Bool
    var customEditor = false
    var host: EditorProcess.Host = .editor
    var rangeOmitted = false

    var secure: Bool { protected || role == kAXSecureTextFieldSubrole || subrole == kAXSecureTextFieldSubrole }
    static func textRole(_ role: String) -> Bool {
        [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, kAXSearchFieldSubrole].contains(role)
    }
    var editable: Bool { Self.textRole(role) || (customEditor && [kAXGroupRole, "AXWebArea"].contains(role)) }
    var terminalPane: Bool { host == .terminal && role == kAXTextAreaRole }

    func rejectsInput(_ text: String) -> Bool {
        guard host == .terminal || host == .spotlight else { return false }
        let disallowed = CharacterSet.controlCharacters.union(.newlines)
        return text.isEmpty || text.rangeOfCharacter(from: disallowed) != nil
    }

    var hasValidSelection: Bool {
        guard let selection, selection.location >= 0, selection.length >= 0 else { return false }
        return selection.length < NSNotFound - selection.location
    }

    var acceptsSelection: Bool {
        if rangeOmitted { return selection == nil && (terminalPane || host == .spotlight) }
        return hasValidSelection && (!terminalPane || selection?.length == 0)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.pid == rhs.pid && lhs.role == rhs.role && lhs.subrole == rhs.subrole
            && lhs.selection?.location == rhs.selection?.location
            && lhs.selection?.length == rhs.selection?.length && lhs.protected == rhs.protected
            && lhs.customEditor == rhs.customEditor && lhs.host == rhs.host && lhs.rangeOmitted == rhs.rangeOmitted
    }

    func allows(_ current: Self, sameElement: Bool) -> Bool {
        sameElement && !secure && !current.secure && editable && acceptsSelection && self == current
    }

    func sameField(as current: Self, sameElement: Bool) -> Bool {
        sameElement && !secure && !current.secure && editable && current.editable && pid == current.pid
            && host == current.host && role == current.role && subrole == current.subrole
    }

    func confirmsInsertion(in current: Self, sameElement: Bool, utf16Count: Int) -> Bool {
        guard sameField(as: current, sameElement: sameElement), !rangeOmitted, !current.rangeOmitted,
            hasValidSelection, current.hasValidSelection, let before = selection,
            let after = current.selection, utf16Count > 0, after.length == 0
        else { return false }
        let (expected, overflow) = before.location.addingReportingOverflow(utf16Count)
        return !overflow && after.location == expected
    }
}

@MainActor
public final class TextInsertionService {
    public struct Target {
        let editor: FocusedEditor<AXUIElement>

        fileprivate var element: AXUIElement { editor.element }
        fileprivate var state: FieldState { editor.state }
        @MainActor var applicationName: String? {
            if state.host == .spotlight { return "Spotlight" }
            return NSRunningApplication(processIdentifier: state.pid)?.localizedName
        }
    }

    public enum Destination {
        case editable(Target)
        case secure
        case unverifiedSecureInput
        case manual
        case unavailable(EditorIssue)

        public var isTerminalPane: Bool {
            guard case .editable(let target) = self else { return false }
            return target.state.terminalPane
        }

        @MainActor public func plan(allowPaste: Bool) -> DeliveryPlan {
            switch self {
            case .secure, .unverifiedSecureInput: return .blocked
            case .manual, .unavailable: return .copyOnly
            case .editable(let target):
                switch target.editor.method(allowPaste: allowPaste) {
                case .insert: return .insert(target.applicationName)
                case .paste: return .paste(target.applicationName)
                case .copy: return .copyOnly
                }
            }
        }
    }

    private let clipboard: ClipboardLease
    let foreground: () -> FocusResult<AXUIElement>
    let checkForeground: () -> BrowserCheck.Reading
    let inputCounts: () -> [UInt32]
    let waitForCaret: @MainActor () async throws -> Void
    private let post: (CGEvent, pid_t) -> Void

    public convenience init(pasteboard: NSPasteboard = .general) {
        let editor = ForegroundEditor()
        self.init(board: pasteboard, checkForeground: editor.check, foreground: editor.capture)
    }

    init(
        board: NSPasteboard, post: @escaping (CGEvent, pid_t) -> Void = { $0.postToPid($1) },
        waitForCaret: @escaping @MainActor () async throws -> Void = {
            try await Task.sleep(for: .milliseconds(60))
        },
        inputCounts: @escaping () -> [UInt32] = BrowserCheck.inputCounts,
        checkForeground: (() -> BrowserCheck.Reading)? = nil,
        foreground: @escaping () -> FocusResult<AXUIElement>
    ) {
        clipboard = ClipboardLease(board: board)
        self.post = post
        self.foreground = foreground
        self.inputCounts = inputCounts
        self.checkForeground = checkForeground ?? { (foreground(), nil) }
        self.waitForCaret = waitForCaret
    }

    public static var authorized: Bool { AXIsProcessTrusted() }
    public var pasteInFlight: Bool { clipboard.inFlight }

    public func editorStatus(allowPaste: Bool, includingApplication: Bool = false) -> EditorCheck {
        switch foreground() {
        case .found(let editor):
            let message = editor.readiness(allowPaste: allowPaste)
            guard includingApplication, editor.state.host != .spotlight,
                let name = Target(editor: editor).applicationName
            else { return .ready(message) }
            return .ready("\(name) · \(message)")
        case .secure: return .secure
        case .awaitingCaret: return .unavailable(.selection)
        case .unverifiedSecureInput: return .unverifiedSecureInput
        case .unavailable(let issue): return .unavailable(issue)
        }
    }

    public func capture() -> Destination {
        foreground().destination
    }
}

extension TextInsertionService {
    private enum Validation {
        case ready(Target)
        case stop(InsertionResult)
    }

    private func check(_ target: Target, against destination: Destination) -> Validation {
        guard destination.secureInputActive == target.editor.secureInputActive else { return .stop(.blocked) }
        switch destination {
        case .secure, .unverifiedSecureInput: return .stop(.blocked)
        case .editable(let current)
        where target.state.allows(
            current.state, sameElement: target.editor.sameControl(as: current.editor)
        ): return .ready(current)
        case .unavailable(.accessibility): return .stop(.accessRequired)
        case .unavailable(let issue): return .stop(.manual(issue.message))
        default: return .stop(.manual(EditorIssue.changed.message))
        }
    }

    static func manualResult(for original: Destination = .manual, when current: Destination) -> InsertionResult {
        guard original.recordingBlock == nil, current.recordingBlock == nil,
            original.secureInputActive == current.secureInputActive
        else { return .blocked }
        if case .unavailable(.accessibility) = current { return .accessRequired }
        if case .unavailable(.accessibility) = original {
            return .manual("Typing access changed. Copy this result and start again at your cursor.")
        }
        if case .unavailable(let issue) = original { return .manual(issue.message) }
        return .manual("No editable field was available. Copy the text manually.")
    }

    private enum Confirmation { case inserted, secure, checkPaste, unchanged, uncertain }

    private func confirmation(_ target: Target, utf16Count: Int) -> Confirmation {
        let destination = capture()
        guard destination.secureInputActive == target.editor.secureInputActive else { return .secure }
        switch destination {
        case .secure, .unverifiedSecureInput: return .secure
        case .editable(let current):
            let same = target.editor.sameControl(as: current.editor)
            if target.state.confirmsInsertion(in: current.state, sameElement: same, utf16Count: utf16Count) {
                return .inserted
            }
            // Terminal redraws can move the reported caret independently of the pasted text.
            if target.state.terminalPane, target.state.sameField(as: current.state, sameElement: same) {
                return .checkPaste
            }
            if target.state.rangeOmitted && same && target.state == current.state { return .checkPaste }
            if same && target.state == current.state { return .unchanged }
            return .uncertain
        default: return .uncertain
        }
    }

    public func deliver(
        _ text: String, to destination: Destination, allowPaste: Bool,
        confirmedPaste: (@MainActor () -> Void)? = nil,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) -> InsertionResult {
        let attempt = submit(
            text, to: destination, allowPaste: allowPaste, confirmedPaste: confirmedPaste, report: report)
        switch attempt {
        case .resolved(let outcome): return outcome
        case .awaitingCaret: return Self.unconfirmedInsertion
        }
    }

    public func deliverAndVerify(
        _ text: String, to destination: Destination, allowPaste: Bool,
        confirmedPaste: (@MainActor () -> Void)? = nil,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) async -> InsertionResult {
        guard !Task.isCancelled, destination.recordingBlock == nil else { return .blocked }
        let current = await beforeDelivery(to: destination)
        guard !Task.isCancelled else { return .blocked }
        let attempt = submit(
            text, to: destination, current: current, allowPaste: allowPaste,
            confirmedPaste: confirmedPaste, report: report)
        switch attempt {
        case .resolved(let outcome): return outcome
        case .awaitingCaret(let target):
            // Some renderers acknowledge a write before publishing the new range. Only re-read the caret.
            do {
                try await Task.sleep(for: .milliseconds(100))
            } catch is CancellationError {
                return .blocked
            } catch {
                return Self.unconfirmedInsertion
            }
            switch confirmation(target, utf16Count: text.utf16.count) {
            case .inserted: return .inserted
            case .secure: return .blocked
            default: return Self.unconfirmedInsertion
            }
        }
    }

    private enum Submission {
        case resolved(InsertionResult)
        case awaitingCaret(Target)
    }

    private static let unconfirmedInsertion = InsertionResult.manual(
        "Insertion could not be confirmed. Check the destination before copying.")

    private func submit(
        _ text: String, to destination: Destination, current: Destination? = nil, allowPaste: Bool,
        confirmedPaste: (@MainActor () -> Void)?, report: @escaping @MainActor (PasteIssue) -> Void
    ) -> Submission {
        if destination.recordingBlock != nil { return .resolved(.blocked) }
        guard case .editable(let original) = destination else {
            return .resolved(Self.manualResult(for: destination, when: current ?? capture()))
        }
        let target: Target
        switch check(original, against: current ?? capture()) {
        case .ready(let current): target = current
        case .stop(let outcome): return .resolved(outcome)
        }
        guard !target.state.rejectsInput(text) else {
            return .resolved(.manual("Terminal and Spotlight input needs one line without control characters."))
        }
        if let result = replaceSelection(text, in: target) { return result }
        guard allowPaste else { return .resolved(.manual("This field requires paste. Clipboard fallback is off.")) }
        return .resolved(paste(text, into: target, confirmed: confirmedPaste, report: report))
    }

    private func replaceSelection(_ text: String, in target: Target) -> Submission? {
        guard target.editor.canReplaceSelection, !target.state.terminalPane else { return nil }
        let key = kAXSelectedTextAttribute as CFString
        let result = AXUIElementSetAttributeValue(target.element, key, text as CFString)
        if result == .attributeUnsupported || result == .notImplemented { return nil }
        if result == .success {
            switch confirmation(target, utf16Count: text.utf16.count) {
            case .inserted: return .resolved(.inserted)
            case .secure: return .resolved(.blocked)
            case .unchanged: return .awaitingCaret(target)
            case .checkPaste, .uncertain: break
            }
        }
        return .resolved(Self.unconfirmedInsertion)
    }

    private func paste(
        _ text: String, into target: Target,
        confirmed: (@MainActor () -> Void)?,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) -> InsertionResult {
        guard let source = CGEventSource(stateID: .privateState),
            let keyDown = CGEvent(
                keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return .manual("Could not prepare a paste.") }
        do {
            try clipboard.begin(text)
            if case .stop(let mismatch) = check(target, against: capture()) {
                try clipboard.restore()
                return mismatch
            }
            guard clipboard.ownsContents else {
                try clipboard.restore()
                return .manual("The clipboard changed before paste. Copy the text when ready.")
            }
            for event in [keyDown, keyUp] {
                event.flags = .maskCommand
                post(event, target.state.pid)
            }
            let count = text.utf16.count
            clipboard.finishAfterPaste { [weak self] error in
                if let error { report(.clipboard(error)) }
                self?.review(target, count: count, confirmed: confirmed, report: report)
            }
            return .pastePosted
        } catch {
            return .manual(error.localizedDescription)
        }
    }

    private func review(
        _ target: Target, count: Int, confirmed: (@MainActor () -> Void)?, report: @MainActor (PasteIssue) -> Void
    ) {
        switch confirmation(target, utf16Count: count) {
        case .inserted: confirmed?()
        case .secure: break
        case .checkPaste: report(.checkPaste)
        case .uncertain, .unchanged: report(.unconfirmed)
        }
    }

    public func copy(_ text: String) throws { try clipboard.copy(text) }
    public func restore() throws { try clipboard.restore() }
}

extension TextInsertionService.Destination {
    public func checkingApplication(unchanged: Bool) -> Self {
        guard !unchanged, recordingBlock == nil else { return self }
        return secureInputActive ? .unverifiedSecureInput : .unavailable(.changed)
    }

    public var recordingBlock: EditorCheck? {
        switch self {
        case .secure: .secure
        case .unverifiedSecureInput: .unverifiedSecureInput
        case .manual, .unavailable, .editable: nil
        }
    }

    fileprivate var secureInputActive: Bool {
        guard case .editable(let target) = self else { return false }
        return target.editor.secureInputActive
    }
}
