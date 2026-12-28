import ApplicationServices
import Foundation

struct EditorProcess: Equatable {
    enum Host: Equatable {
        case editor, spotlight, terminal
        case webPaste(WebEditor)

        var webEditor: WebEditor? {
            guard case .webPaste(let editor) = self else { return nil }
            return editor
        }
    }

    enum WebEditor: Equatable {
        case page, chatGPT, grokBot, vsCode

        var requiresTextArea: Bool { self != .page }

        func matches(role: String, classes: @autoclosure () -> [String]?) -> Bool {
            guard requiresTextArea else { return true }
            // An embedded terminal can expose a writable text area too.
            guard role == kAXTextAreaRole, let names = classes(), !names.contains("xterm-helper-textarea") else {
                return false
            }
            if self == .chatGPT { return names.contains("ProseMirror") && names.contains("ProseMirror-focused") }
            if self == .grokBot { return names.contains("tiptap") && names.contains("ProseMirror") }
            return self == .vsCode && (names.contains("native-edit-context") || names.contains("inputarea"))
        }
    }

    let pid: pid_t
    let host: Host

    init(pid: pid_t, bundleID: String?) {
        self.pid = pid
        switch bundleID {
        case "com.apple.Safari", "com.anthropic.claudefordesktop", "com.google.Chrome", "com.brave.Browser":
            host = .webPaste(.page)
        case "com.openai.codex": host = .webPaste(.chatGPT)
        case "com.anysphere.sand": host = .webPaste(.grokBot)
        case "com.microsoft.VSCode": host = .webPaste(.vsCode)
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
