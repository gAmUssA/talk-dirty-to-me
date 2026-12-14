import AppKit
import ApplicationServices
import Carbon.HIToolbox

public enum PasteIssue: Equatable, Sendable {
    case clipboard(String)
    case unconfirmed
}

public enum InsertionResult: Equatable, Sendable {
    case inserted, pastePosted
    case manual(String)
    case accessRequired
    case blocked
}

struct FieldState: Equatable {
    let pid: pid_t
    let role: String
    let subrole: String?
    let selection: CFRange?
    let protected: Bool
    var customEditor = false

    var secure: Bool { protected || role == kAXSecureTextFieldSubrole || subrole == kAXSecureTextFieldSubrole }
    static func textRole(_ role: String) -> Bool {
        [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, kAXSearchFieldSubrole].contains(role)
    }
    var editable: Bool { Self.textRole(role) || (customEditor && [kAXGroupRole, "AXWebArea"].contains(role)) }

    var hasValidSelection: Bool {
        guard let selection, selection.location >= 0, selection.length >= 0 else { return false }
        return selection.length < NSNotFound - selection.location
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.pid == rhs.pid && lhs.role == rhs.role && lhs.subrole == rhs.subrole
            && lhs.selection?.location == rhs.selection?.location
            && lhs.selection?.length == rhs.selection?.length && lhs.protected == rhs.protected
            && lhs.customEditor == rhs.customEditor
    }

    func allows(_ current: Self, sameElement: Bool) -> Bool {
        sameElement && !secure && !current.secure && editable && hasValidSelection && self == current
    }

    func confirmsInsertion(in current: Self, sameElement: Bool, utf16Count: Int) -> Bool {
        guard sameElement, !secure, !current.secure, editable, current.editable, pid == current.pid,
            hasValidSelection, current.hasValidSelection,
            role == current.role, subrole == current.subrole, let before = selection,
            let after = current.selection, utf16Count > 0, after.length == 0
        else { return false }
        let (expected, overflow) = before.location.addingReportingOverflow(utf16Count)
        return !overflow && after.location == expected
    }
}

@MainActor
public final class TextInsertionService {
    public struct Target {
        fileprivate let editor: FocusedEditor<AXUIElement>

        fileprivate var element: AXUIElement { editor.element }
        fileprivate var state: FieldState { editor.state }
    }

    public enum Destination {
        case editable(Target)
        case secure
        case manual
        case unavailable(EditorIssue)
    }

    private let clipboard: ClipboardLease
    private let foreground: () -> FocusResult<AXUIElement>

    public convenience init() {
        let editor = ForegroundEditor()
        self.init(board: .general, foreground: editor.capture)
    }

    init(board: NSPasteboard, foreground: @escaping () -> FocusResult<AXUIElement>) {
        clipboard = ClipboardLease(board: board)
        self.foreground = foreground
    }

    public static var authorized: Bool { AXIsProcessTrusted() }

    public func editorStatus(allowPaste: Bool) -> EditorCheck {
        switch foreground() {
        case .found(let editor): .ready(editor.readiness(allowPaste: allowPaste))
        case .secure: .secure
        case .unavailable(let issue): .unavailable(issue)
        }
    }

    public func capture() -> Destination {
        switch foreground() {
        case .secure: .secure
        case .unavailable(let issue): .unavailable(issue)
        case .found(let editor): .editable(Target(editor: editor))
        }
    }

    private enum Validation {
        case ready(Target)
        case stop(InsertionResult)
    }

    private func check(_ target: Target) -> Validation {
        switch capture() {
        case .secure: return .stop(.blocked)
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
        if case .secure = current { return .blocked }
        if case .unavailable(.accessibility) = current { return .accessRequired }
        if case .unavailable(.accessibility) = original {
            return .manual("Typing access changed. Copy this result and start again at your cursor.")
        }
        if case .unavailable(let issue) = original { return .manual(issue.message) }
        return .manual("No editable field was available. Copy the text manually.")
    }

    private func confirmation(_ target: Target, utf16Count: Int) -> InsertionResult {
        switch capture() {
        case .secure: return .blocked
        case .editable(let current)
        where target.state.confirmsInsertion(
            in: current.state, sameElement: target.editor.sameControl(as: current.editor), utf16Count: utf16Count
        ): return .inserted
        default: return .manual("Insertion could not be confirmed. Check the destination before copying.")
        }
    }

    public func deliver(
        _ text: String, to destination: Destination, allowPaste: Bool,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) -> InsertionResult {
        if case .secure = destination { return .blocked }
        guard case .editable(let original) = destination else {
            return Self.manualResult(for: destination, when: capture())
        }
        let target: Target
        switch check(original) {
        case .ready(let current): target = current
        case .stop(let outcome): return outcome
        }
        if target.editor.canReplaceSelection {
            let key = kAXSelectedTextAttribute as CFString
            let result = AXUIElementSetAttributeValue(target.element, key, text as CFString)
            if result == .success { return confirmation(target, utf16Count: text.utf16.count) }
            if result != .attributeUnsupported && result != .notImplemented {
                return .manual("Insertion could not be confirmed. Check the destination before copying.")
            }
        }
        guard allowPaste else { return .manual("This field requires paste. Clipboard fallback is off.") }
        return paste(text, into: target, report: report)
    }

    private func paste(
        _ text: String, into target: Target,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) -> InsertionResult {
        guard let source = CGEventSource(stateID: .privateState),
            let keyDown = CGEvent(
                keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false)
        else { return .manual("Could not prepare a paste.") }
        do {
            try clipboard.begin(text)
            if case .stop(let mismatch) = check(target) {
                try clipboard.restore()
                return mismatch
            }
            guard clipboard.ownsContents else {
                try clipboard.restore()
                return .manual("The clipboard changed before paste. Copy the text when ready.")
            }
            for event in [keyDown, keyUp] {
                event.flags = .maskCommand
                event.postToPid(target.state.pid)
            }
            let count = text.utf16.count
            clipboard.finishAfterPaste { [weak self] error in
                if let error { report(.clipboard(error)) }
                guard let self else { return }
                if case .manual = confirmation(target, utf16Count: count) { report(.unconfirmed) }
            }
            return .pastePosted
        } catch {
            return .manual(error.localizedDescription)
        }
    }

    public func copy(_ text: String) throws { try clipboard.copy(text) }
    public func restore() throws { try clipboard.restore() }
}
