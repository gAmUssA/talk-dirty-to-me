import ApplicationServices

/// A single check can outlive the focused control. Keep only classifications that are safe to share.
public enum EditorDiagnostic: Equatable, Sendable {
    public enum Field: Equatable, Sendable {
        case terminal, web, search, textField, textArea, comboBox, custom
    }

    public enum Method: Equatable, Sendable {
        case insert, paste, copy
    }

    public enum Restriction: Equatable, Sendable {
        case signalChanged, window, nonstandard
        case unavailable(EditorIssue)
    }

    case ready(Field, Method, rangeOmitted: Bool, secureInput: Bool)
    case unavailable(EditorIssue)
    case protectedField
    case unverified(Restriction)
}

extension FocusedEditor {
    func method(allowPaste: Bool) -> EditorDiagnostic.Method {
        if canReplaceSelection && !state.terminalPane { return .insert }
        return allowPaste ? .paste : .copy
    }

    var field: EditorDiagnostic.Field {
        if state.terminalPane { return .terminal }
        if webText { return .web }
        if state.host == .spotlight || state.subrole == kAXSearchFieldSubrole { return .search }
        switch state.role {
        case kAXTextAreaRole: return .textArea
        case kAXSearchFieldSubrole: return .search
        case kAXTextFieldRole: return .textField
        case kAXComboBoxRole: return .comboBox
        default: return .custom
        }
    }
}

extension FocusResult {
    func diagnostic(allowPaste: Bool) -> EditorDiagnostic {
        switch self {
        case .found(let editor):
            .ready(
                editor.field, editor.method(allowPaste: allowPaste), rangeOmitted: editor.state.rangeOmitted,
                secureInput: editor.secureInputActive)
        case .secure: .protectedField
        case .unverifiedSecureInput(let reason): .unverified(reason)
        case .awaitingCaret: .unavailable(.selection)
        case .unavailable(let issue): .unavailable(issue)
        }
    }
}
