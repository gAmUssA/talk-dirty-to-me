import Foundation

struct EditorProcess: Equatable {
    enum Host: Equatable {
        case editor, safari, spotlight, terminal
    }

    let pid: pid_t
    let host: Host

    init(pid: pid_t, bundleID: String?) {
        self.pid = pid
        switch bundleID {
        case "com.apple.Safari": host = .safari
        case "com.apple.Spotlight": host = .spotlight
        case "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "com.superlogical.rex":
            host = .terminal
        default: host = .editor
        }
    }

    static func destination(
        front: Self?, focused: Self?, application: Self?, ownPID: pid_t
    ) -> Self? {
        // Spotlight can own the keyboard while the previous app still reports a focused editor.
        let owner = focused ?? application ?? front
        guard let owner, owner.pid > 0, owner.pid != ownPID else { return nil }
        if owner.host == .spotlight { return owner }
        guard owner == front, application == nil || application == owner else { return nil }
        return owner
    }
}
