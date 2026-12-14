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
    case blocked
}

struct FieldState: Equatable {
    let pid: pid_t
    let role: String
    let subrole: String?
    let selection: CFRange?
    let protected: Bool

    var secure: Bool { protected || subrole == kAXSecureTextFieldSubrole }
    var editable: Bool { [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole].contains(role) }

    var hasValidSelection: Bool {
        guard let selection, selection.location >= 0, selection.length >= 0 else { return false }
        return selection.length < NSNotFound - selection.location
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.pid == rhs.pid && lhs.role == rhs.role && lhs.subrole == rhs.subrole
            && lhs.selection?.location == rhs.selection?.location
            && lhs.selection?.length == rhs.selection?.length && lhs.protected == rhs.protected
    }

    func allows(_ current: Self, sameElement: Bool) -> Bool {
        sameElement && !secure && !current.secure && editable && hasValidSelection && self == current
    }

    func confirmsPaste(in current: Self, sameElement: Bool, utf16Count: Int) -> Bool {
        guard sameElement, !secure, !current.secure, editable, pid == current.pid,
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
        fileprivate let element: AXUIElement
        fileprivate let state: FieldState
    }

    public enum Destination {
        case editable(Target)
        case secure
        case manual
    }

    private let clipboard = ClipboardLease()
    public init() {}

    public static var authorized: Bool { AXIsProcessTrusted() }

    public func capture() -> Destination {
        guard !IsSecureEventInputEnabled() else { return .secure }
        guard Self.authorized, let front = NSWorkspace.shared.frontmostApplication,
            front.processIdentifier != ProcessInfo.processInfo.processIdentifier
        else { return .manual }
        let app = AXUIElementCreateApplication(front.processIdentifier)
        guard AXUIElementSetMessagingTimeout(app, 0.10) == .success,
            let focused = attribute(app, kAXFocusedUIElementAttribute),
            CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return .manual }
        let element = unsafeDowncast(focused, to: AXUIElement.self)
        var pid: pid_t = 0
        guard AXUIElementSetMessagingTimeout(element, 0.10) == .success,
            AXUIElementGetPid(element, &pid) == .success, pid == front.processIdentifier,
            let control = ControlSnapshot<AXUIElement>.read(element)
        else { return .manual }
        switch FieldProtection.assess(control, read: ControlSnapshot<AXUIElement>.read) {
        case .secure: return .secure
        case .unknown: return .manual
        case .clear: break
        }
        let state = FieldState(
            pid: pid, role: control.role, subrole: control.subrole,
            selection: selection(element), protected: control.protected
        )
        guard state.editable, state.hasValidSelection, attribute(element, kAXEnabledAttribute) as? Bool != false
        else { return .manual }
        return .editable(Target(element: element, state: state))
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private func selection(_ element: AXUIElement) -> CFRange? {
        guard let raw = attribute(element, kAXSelectedTextRangeAttribute),
            CFGetTypeID(raw) == AXValueGetTypeID()
        else { return nil }
        let value = unsafeDowncast(raw, to: AXValue.self)
        var range = CFRange()
        guard AXValueGetType(value) == .cfRange, AXValueGetValue(value, .cfRange, &range) else { return nil }
        return range
    }

    private func check(_ target: Target) -> InsertionResult? {
        switch capture() {
        case .secure: return .blocked
        case .editable(let current)
        where target.state.allows(
            current.state, sameElement: CFEqual(target.element, current.element)
        ): return nil
        default: return .manual("The destination changed. Copy your text when ready.")
        }
    }

    static func manualResult(when current: Destination) -> InsertionResult {
        if case .secure = current { return .blocked }
        return .manual("No editable field was available. Copy the text manually.")
    }

    public func deliver(
        _ text: String, to destination: Destination, allowPaste: Bool,
        report: @escaping @MainActor (PasteIssue) -> Void
    ) -> InsertionResult {
        if case .secure = destination { return .blocked }
        guard case .editable(let target) = destination else {
            return Self.manualResult(when: capture())
        }
        if let mismatch = check(target) { return mismatch }
        let key = kAXSelectedTextAttribute as CFString
        var writable = DarwinBoolean(false)
        if AXUIElementIsAttributeSettable(target.element, key, &writable) == .success, writable.boolValue {
            if let mismatch = check(target) { return mismatch }
            let result = AXUIElementSetAttributeValue(target.element, key, text as CFString)
            if result == .success { return .inserted }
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
            if let mismatch = check(target) {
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
                switch capture() {
                case .secure: return
                case .editable(let current)
                where target.state.confirmsPaste(
                    in: current.state, sameElement: CFEqual(target.element, current.element), utf16Count: count
                ): return
                default: report(.unconfirmed)
                }
            }
            return .pastePosted
        } catch {
            return .manual(error.localizedDescription)
        }
    }

    public func copy(_ text: String) throws { try clipboard.copy(text) }
    public func restore() throws { try clipboard.restore() }
}
