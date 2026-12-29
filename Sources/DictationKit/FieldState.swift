import ApplicationServices
import Foundation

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
