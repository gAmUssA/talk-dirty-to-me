import ApplicationServices
import Foundation

public enum EditorIssue: Equatable, Sendable {
    case accessibility, focus, changed, readOnly, selection, inaccessible

    var message: String {
        switch self {
        case .accessibility: "macOS hasn’t given this copy permission to type in other apps."
        case .focus: "Place the cursor in an editor before you start dictating."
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
    case unavailable(EditorIssue)

    public var message: String {
        switch self {
        case .ready(let message): message
        case .secure: "Secure input is active. Dictation is blocked."
        case .unavailable(let issue): issue.message
        }
    }
}

struct FocusedEditor<Element: Equatable> {
    let element: Element
    let window: Element?
    let state: FieldState
    let canReplaceSelection: Bool

    func sameControl(as other: Self) -> Bool {
        element == other.element && window == other.window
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
    case secure
    case unavailable(EditorIssue)
}

struct EditorFocus<Element: Equatable> {
    typealias Node = (element: Element, control: ControlSnapshot<Element>)

    let belongsToApp: (Element) -> Bool
    let link: (Element, String) -> Element?
    let read: (Element) -> ControlSnapshot<Element>?
    let selection: (Element) -> EditorSelection?
    var host: EditorProcess.Host = .editor

    func resolve(
        pid: pid_t, application: Element, system: Element, systemFocus: Element? = nil
    ) -> FocusResult<Element> {
        let result = candidate(pid: pid, application: application, system: system, systemFocus: systemFocus)
        guard host != .editor, case .found(let editor) = result, let window = editor.window else { return result }
        if let active = link(application, kAXFocusedWindowAttribute), active != window {
            return .unavailable(.changed)
        }
        // Split panes can share the same window and caret range while focus moves between them.
        if editor.state.terminalPane, let focused = link(application, kAXFocusedUIElementAttribute) {
            guard focused == editor.element || focused == systemFocus || focused == window || focused == application
            else { return .unavailable(.changed) }
        }
        return result
    }

    private func candidate(
        pid: pid_t, application: Element, system: Element, systemFocus: Element?
    ) -> FocusResult<Element> {
        let key = kAXFocusedUIElementAttribute
        if host != .editor, let systemFocus, systemFocus != application {
            return inspect(systemFocus, pid: pid, container: nil, alternate: application)
        }
        if let focused = link(application, key), focused != application {
            return inspect(focused, pid: pid, container: nil, alternate: system)
        }
        if let focused = link(system, key), focused != application {
            return inspect(focused, pid: pid, container: nil, alternate: application)
        }
        guard let window = link(application, kAXFocusedWindowAttribute), belongsToApp(window),
            let focused = link(window, key)
        else { return .unavailable(.focus) }
        return inspect(focused, pid: pid, container: window, alternate: system)
    }

    private func inspect(
        _ focused: Element, pid: pid_t, container: Element?, alternate: Element
    ) -> FocusResult<Element> {
        guard belongsToApp(focused) else { return .unavailable(.changed) }
        guard let first = read(focused) else { return .unavailable(.inaccessible) }
        var path: [Node] = [(focused, first)]
        let protection = FieldProtection.assess(
            first, visit: { path.append(($0, $1)) },
            read: { belongsToApp($0) ? read($0) : nil })
        switch protection {
        case .secure: return .secure
        case .unknown: return .unavailable(.inaccessible)
        case .clear: break
        }
        if let container, !path.contains(where: { $0.element == container }) {
            return .unavailable(.changed)
        }
        let result = resolvePath(path, pid: pid)
        // Only follow an explicit focus link from a wrapper. Never pick a nearby text field.
        guard case .unavailable(.focus) = result, container == nil,
            [kAXWindowRole, kAXGroupRole, kAXScrollAreaRole, "AXWebArea"].contains(first.role),
            let nested = link(focused, kAXFocusedUIElementAttribute)
                ?? link(alternate, kAXFocusedUIElementAttribute),
            nested != focused
        else { return result }
        return inspect(nested, pid: pid, container: focused, alternate: alternate)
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
            guard let input = selection(node.element) else { return .unavailable(.inaccessible) }
            if !standard, input.editable != true, role != kAXGroupRole || input.writesSelection != true {
                if role == kAXGroupRole { continue }
                break
            }
            let state = FieldState(
                pid: pid, role: role, subrole: node.control.subrole, selection: input.range,
                protected: node.control.protected, customEditor: !standard, host: host,
                rangeOmitted: input.rangeOmitted)
            if state.terminalPane && index != 0 { return .unavailable(.focus) }
            if let issue = eligibility(state, input: input, window: window) { return .unavailable(issue) }
            return .found(
                FocusedEditor(
                    element: node.element, window: window, state: state,
                    canReplaceSelection: input.writesSelection == true && !state.terminalPane && !state.rangeOmitted
                ))
        }
        return .unavailable(.focus)
    }

    private func eligibility(_ state: FieldState, input: EditorSelection, window: Element?) -> EditorIssue? {
        guard input.enabled != false else { return .readOnly }
        if state.terminalPane || host == .spotlight {
            guard window != nil, !state.customEditor else { return .inaccessible }
        }
        if !state.terminalPane {
            let search =
                host == .spotlight && input.editable != false
                && (state.role == kAXSearchFieldSubrole || state.subrole == kAXSearchFieldSubrole)
            guard input.supportsEditing || search else { return .readOnly }
        }
        return state.acceptsSelection ? nil : .selection
    }
}
