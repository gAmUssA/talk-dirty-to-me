import ApplicationServices
import Foundation

public enum EditorIssue: Equatable, Sendable {
    case accessibility, focus, browser, changed, readOnly, selection, inaccessible

    var message: String {
        switch self {
        case .accessibility: "macOS hasn’t given this copy permission to type in other apps."
        case .focus: "Couldn’t verify the editor. Choose Copy, then paste at your cursor."
        case .browser: "The window hasn’t shared a focused control. Click in the text box and check again."
        case .changed: "The destination changed. Copy your text when ready."
        case .readOnly: "This field doesn’t allow editing. Choose Copy after dictating."
        case .selection: "The editor didn’t report a single caret or selection. Choose Copy after dictating."
        case .inaccessible:
            "The editor didn’t share enough information to type safely. Choose Copy after dictating."
        }
    }
}

public enum EditorCheck: Equatable, Sendable {
    case ready(String)
    case secure
    case unverifiedSecureInput
    case unavailable(EditorIssue)

    public var message: String {
        switch self {
        case .ready(let message): message
        case .secure: "Dictation is blocked in secure fields."
        case .unverifiedSecureInput:
            "macOS Secure Input blocked recording. Finish password entry, then use Check Editor in the waveform menu."
        case .unavailable(let issue): issue.message
        }
    }
}

struct FocusedEditor<Element: Equatable> {
    let element: Element
    let window: Element?
    let state: FieldState
    let canReplaceSelection: Bool
    var webText = false
    var secureInputActive = false

    private var requiresWebPaste: Bool { webText && state.host.webEditor != nil }

    var resolution: FocusResult<Element> {
        if state.acceptsSelection { return .found(self) }
        // A missing range can settle. Invalid or conflicting ranges must stay rejected.
        guard FieldState.textRole(state.role), window != nil, state.rangeOmitted, state.selection == nil else {
            return .unavailable(.selection)
        }
        return .awaitingCaret(self)
    }

    func sameControl(as other: Self) -> Bool {
        // Losing a web ancestor must not turn a planned paste into a direct edit.
        element == other.element && window == other.window && requiresWebPaste == other.requiresWebPaste
    }

    func readiness(allowPaste: Bool) -> String {
        if state.terminalPane {
            return allowPaste
                ? "Terminal pane found. Dictation pastes one line without pressing Return."
                : "Terminal panes need temporary paste. Enable it in Privacy or choose Copy after dictating."
        }
        if state.host == .spotlight {
            if canReplaceSelection { return "Spotlight search found. Dictation can type here." }
            if allowPaste { return "Spotlight search found. Dictation uses temporary paste." }
        }
        if canReplaceSelection { return "Cursor found. This editor supports direct insertion." }
        if allowPaste { return "Cursor found. This editor uses temporary paste." }
        return "This editor needs temporary paste. Enable it in Privacy or choose Copy after dictating."
    }
}

enum FocusResult<Element: Equatable> {
    case found(FocusedEditor<Element>)
    case awaitingCaret(FocusedEditor<Element>)
    case secure
    case unverifiedSecureInput(EditorDiagnostic.Restriction)
    case unavailable(EditorIssue)

    var identified: FocusedEditor<Element>? {
        switch self {
        case .found(let editor), .awaitingCaret(let editor): editor
        default: nil
        }
    }
}

enum FocusLink<Element> {
    case reported(Element?)
    case failed

    var element: Element? {
        if case .reported(let value) = self { return value }
        return nil
    }

    var didFail: Bool {
        if case .failed = self { return true }
        return false
    }
}

struct EditorFocus<Element: Equatable> {
    typealias Node = (element: Element, control: ControlSnapshot<Element>)

    let belongsToApp: (Element) -> Bool
    let link: (Element, String) -> FocusLink<Element>
    let read: (Element) -> ControlSnapshot<Element>?
    let selection: (Element, _ webText: Bool) -> EditorSelection?
    var host: EditorProcess.Host = .editor
    var webClasses: (Element) -> [String]? = { _ in nil }

    func resolve(
        pid: pid_t, application: Element, system: Element, systemFocus: Element? = nil
    ) -> FocusResult<Element> {
        let key = kAXFocusedUIElementAttribute
        let systemLink = systemFocus.map { FocusLink<Element>.reported($0) } ?? link(system, key)
        let appLink = link(application, key)
        let systemField = systemLink.element == application ? nil : systemLink.element
        let appField = appLink.element == application ? nil : appLink.element
        let primary: Element?
        switch host {
        case .editor, .webPaste: primary = appField ?? systemField
        case .terminal, .spotlight: primary = systemField ?? appField
        }
        let failed = systemLink.didFail || (appLink.didFail && (host != .spotlight || systemField == nil))
        let result: FocusResult<Element>
        if let primary {
            let other = primary == appField ? systemField : appField
            result = reconcile(primary, other: other, pid: pid)
            if case .secure = result { return .secure }
            if failed { return .unavailable(.inaccessible) }
        } else {
            guard !failed else { return .unavailable(.inaccessible) }
            result = windowFocus(application: application, pid: pid)
        }
        guard let window = result.identified?.window else { return result }
        guard case .reported(let active) = link(application, kAXFocusedWindowAttribute) else {
            return .unavailable(.inaccessible)
        }
        return active == nil || active == window ? result : .unavailable(.changed)
    }

    private func windowFocus(application: Element, pid: pid_t) -> FocusResult<Element> {
        guard case .reported(let active) = link(application, kAXFocusedWindowAttribute) else {
            return .unavailable(.inaccessible)
        }
        guard let window = active, belongsToApp(window) else { return .unavailable(.focus) }
        guard case .reported(let element) = link(window, kAXFocusedUIElementAttribute) else {
            return .unavailable(.inaccessible)
        }
        guard let focused = element else { return .unavailable(.focus) }
        return inspect(focused, pid: pid, containers: [window], alternate: nil)
    }

    private func reconcile(_ first: Element, other: Element?, pid: pid_t) -> FocusResult<Element> {
        let primary = inspect(first, pid: pid, containers: [], alternate: other)
        // Spotlight's system focus can override the application's stale search result.
        guard host != .spotlight, let other, first != other else { return primary }
        if case .secure = primary { return .secure }
        let secondary = inspect(other, pid: pid, containers: [], alternate: first)
        if case .secure = secondary { return .secure }
        guard let editor = primary.identified else { return primary }
        guard let alternate = secondary.identified, editor.sameControl(as: alternate),
            editor.state == alternate.state
        else { return .unavailable(.changed) }
        return primary
    }

    private func inspect(
        _ focused: Element, pid: pid_t, containers: [Element], alternate: Element?
    ) -> FocusResult<Element> {
        guard belongsToApp(focused) else { return .unavailable(.changed) }
        guard let first = read(focused) else { return .unavailable(.inaccessible) }
        var path: [Node] = [(focused, first)]
        let protection = FieldProtection.assess(
            first, windowedComposer: host.webEditor == .chatGPT && first.role == kAXTextAreaRole,
            visit: { path.append(($0, $1)) },
            read: { belongsToApp($0) ? read($0) : nil })
        switch protection {
        case .secure: return .secure
        case .unknown: return .unavailable(.inaccessible)
        case .clear: break
        }
        guard containers.allSatisfy({ parent in path.contains { $0.element == parent } }) else {
            return .unavailable(.changed)
        }
        let result = resolvePath(path, pid: pid)
        // Follow only explicit focus links inside the original containers. Never search siblings.
        let wrappers = [kAXWindowRole, kAXGroupRole, kAXScrollAreaRole, kAXSplitGroupRole, "AXWebArea"]
        guard case .unavailable(.focus) = result, containers.count < 4, wrappers.contains(first.role) else {
            return result
        }
        guard case .reported(let next) = nestedFocus(of: focused, path: path, alternate: alternate) else {
            return .unavailable(.inaccessible)
        }
        guard let nested = next, nested != focused, !containers.contains(nested)
        else { return result }
        return inspect(nested, pid: pid, containers: containers + [focused], alternate: alternate)
    }

    private func nestedFocus(of focused: Element, path: [Node], alternate: Element?) -> FocusLink<Element> {
        let direct = link(focused, kAXFocusedUIElementAttribute)
        guard case .reported(nil) = direct else { return direct }
        guard host != .spotlight, host != .terminal,
            let window = path.first(where: { $0.control.role == kAXWindowRole })?.element,
            focused != window, alternate == nil || alternate == focused || alternate == window
        else { return .reported(alternate) }
        // The enclosing window can name the field when its focused wrapper doesn't expose a child.
        return link(window, kAXFocusedUIElementAttribute)
    }

    private func resolvePath(_ path: [Node], pid: pid_t) -> FocusResult<Element> {
        let window = path.first { $0.control.role == kAXWindowRole }?.element
        for (index, node) in path.enumerated() {
            let role = node.control.role
            let standard = FieldState.textRole(role)
            if role == kAXStaticTextRole { continue }
            guard standard || role == kAXGroupRole || role == "AXWebArea" else { break }
            if !standard && index > 0 {
                if role == kAXGroupRole { continue }
                break
            }
            let webText =
                (standard || host.webEditor?.requiresTextArea == true)
                && path.contains { $0.control.role == "AXWebArea" }
            guard let input = selection(node.element, webText) else { return .unavailable(.inaccessible) }
            if !standard, input.editable != true, role != kAXGroupRole || input.writesSelection != true {
                if role == kAXGroupRole { continue }
                break
            }
            let state = FieldState(
                pid: pid, role: role, subrole: node.control.subrole, selection: input.range,
                protected: node.control.protected, customEditor: !standard, host: host,
                rangeOmitted: input.rangeOmitted)
            if state.terminalPane && index != 0 { return .unavailable(.focus) }
            if let issue = eligibility(state, input: input, in: node.element, window: window, webText: webText) {
                return .unavailable(issue)
            }
            // Some web editors acknowledge AXSelectedText without inserting the replacement.
            let direct =
                input.writesSelection == true && !state.terminalPane && !state.rangeOmitted
                && !(webText && host.webEditor != nil)
            let editor = FocusedEditor(
                element: node.element, window: window, state: state, canReplaceSelection: direct, webText: webText)
            return editor.resolution
        }
        return .unavailable(.focus)
    }

    private func eligibility(
        _ state: FieldState, input: EditorSelection, in element: Element, window: Element?, webText: Bool
    ) -> EditorIssue? {
        guard input.enabled != false else { return .readOnly }
        // WebKit can advertise writable selected text even in a read-only input.
        if webText && input.editable == nil && input.writesValue == false { return .readOnly }
        if webText, let webEditor = host.webEditor {
            guard window != nil, input.editable != nil || input.writesValue != nil,
                webEditor.matches(role: state.role, classes: webClasses(element))
            else { return .inaccessible }
        }
        if state.terminalPane || host == .spotlight {
            guard window != nil, !state.customEditor else { return .inaccessible }
        }
        if !state.terminalPane {
            let search =
                host == .spotlight && input.editable != false
                && (state.role == kAXSearchFieldSubrole || state.subrole == kAXSearchFieldSubrole)
            guard input.supportsEditing || search else { return .readOnly }
            // Even a read-only NSTextView subclass can advertise a selected-text setter.
            let onlySetter = input.editable != true && input.writesValue != true
            if state.rangeOmitted && host != .spotlight && !state.customEditor && onlySetter {
                return .inaccessible
            }
        }
        return nil
    }
}
