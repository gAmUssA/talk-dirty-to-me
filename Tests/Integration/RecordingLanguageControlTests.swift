import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func overrideButtonsAreAccessibleAndLeaveTheEditorFocused() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    _ = try await showTestWindow(fixture)
    let initialKeyWindow = NSApp.keyWindow
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = .keyboard
    var session = DictationSession()
    let start = session.begin(settings) { .ukrainian }
    let request = try #require(start)
    let ready = session.ready(request)
    try #require(ready)
    let language = try #require(session.recordingLanguage)
    #expect(language.announcement == "Ukrainian from the keyboard.")
    let panel = RecordingPanel(coordinator: fixture.coordinator) { Issue.record("Unexpected privacy action") }
    defer { panel.show(.hidden) }
    let picker = RecordingLanguageControl(language: language) { value, id in
        session.chooseLanguage(value, request: id)
    }
    let host = NSHostingView(rootView: picker)
    panel.contentView = host
    panel.show(.recording)
    for appearance in [NSAppearance.Name.aqua, .darkAqua] {
        panel.appearance = NSAppearance(named: appearance)
        try capture(host, name: "Override-\(appearance.rawValue)")
        #expect(host.fittingSize.width == language.controlWidth)
        for choice in language.choices {
            let id = "recording.language.\(choice.rawValue)"
            let button = try #require(control(id, in: host))
            #expect(button.accessibilityLabel?() == choice.name)
            try await pressTestButton(id, in: host)
            #expect(session.preferences.language == choice)
            #expect(session.recordingLanguage?.keyboard == .ukrainian)
            #expect(NSApp.keyWindow == initialKeyWindow && !panel.isKeyWindow)
        }
    }
    session.cancel()
    try await pressTestButton("recording.language.english", in: host)
    #expect(session.phase == .idle)
    #expect(session.preferences.language == .automatic)
}

@Test func automaticFallbackIsExplainedAndNeverOffersAnUnsupportedLanguage() throws {
    var settings = Preferences()
    settings.speech = .gigaam
    settings.language = .keyboard
    var session = DictationSession()
    let request = session.begin(settings) { .ukrainian }
    let id = try #require(request)
    let ready = session.ready(id)
    try #require(ready)
    let start = try #require(session.recordingLanguage)
    #expect(start.selected == .automatic)
    #expect(start.choices == [.automatic, .english, .russian])
    #expect(start.announcement.contains("No matching keyboard language"))
    #expect(start.help(for: .automatic).contains("No matching keyboard language"))
    #expect(start.help(for: .russian).contains("this recording only"))
    let changed = session.chooseLanguage(.english, request: id)
    #expect(changed)
    let manual = try #require(session.recordingLanguage)
    #expect(manual.announcement == "English for this recording.")
    #expect(manual.controlWidth == start.controlWidth)
}
