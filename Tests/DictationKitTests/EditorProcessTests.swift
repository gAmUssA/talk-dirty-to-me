import Testing

@testable import DictationKit

@Test func spotlightOwnsSystemFocusEvenWhenAnotherEditorRemainsActive() {
    let editor = EditorProcess(pid: 27, bundleID: "com.apple.TextEdit")
    let spotlight = EditorProcess(pid: 28, bundleID: "com.apple.Spotlight")
    let local = EditorProcess(pid: 29, bundleID: "io.gamov.example")
    for front in [nil, editor, spotlight, local] {
        let target = EditorProcess.destination(front: front, focused: spotlight, application: front, ownPID: 29)
        #expect(target == spotlight)
        #expect(target?.host == .spotlight)
        #expect(
            EditorProcess.destination(front: front, focused: nil, application: spotlight, ownPID: 29) == spotlight)
    }
    #expect(EditorProcess.destination(front: editor, focused: editor, application: spotlight, ownPID: 29) == nil)
    #expect(EditorProcess.destination(front: spotlight, focused: editor, application: editor, ownPID: 29) == nil)
    #expect(EditorProcess.destination(front: editor, focused: nil, application: nil, ownPID: 29) == editor)
    #expect(EditorProcess.destination(front: editor, focused: editor, application: editor, ownPID: 29) == editor)
    #expect(EditorProcess.destination(front: local, focused: local, application: local, ownPID: 29) == nil)
    #expect(EditorProcess.destination(front: nil, focused: nil, application: nil, ownPID: 29) == nil)
    let invalid = EditorProcess(pid: 0, bundleID: "com.apple.Spotlight")
    #expect(EditorProcess.destination(front: editor, focused: invalid, application: nil, ownPID: 29) == nil)
}

@Test func terminalSupportOnlyAppliesToNamedForegroundHosts() {
    let editor = EditorProcess(pid: 13, bundleID: nil)
    for bundle in ["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "com.superlogical.rex"] {
        let terminal = EditorProcess(pid: 12, bundleID: bundle)
        #expect(terminal.host == .terminal)
        #expect(
            EditorProcess.destination(front: terminal, focused: terminal, application: nil, ownPID: 9) == terminal)
        #expect(
            EditorProcess.destination(front: terminal, focused: nil, application: terminal, ownPID: 9) == terminal)
        #expect(EditorProcess.destination(front: editor, focused: terminal, application: nil, ownPID: 9) == nil)
        #expect(EditorProcess.destination(front: terminal, focused: editor, application: nil, ownPID: 9) == nil)
        #expect(
            EditorProcess.destination(front: terminal, focused: terminal, application: editor, ownPID: 9) == nil)
    }
    for id in [
        nil, "com.apple.Terminal.debug", "com.apple.SpotlightUI", "com.googlecode.iterm", "ghostty",
        "rex", "com.superlogical.rex.server", "com.superlogical.rex.preview", "com.superlogical.Rex"
    ] {
        #expect(EditorProcess(pid: 12, bundleID: id).host == .editor)
    }
}
