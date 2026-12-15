import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func recordingPanelDoesNotTakeFocus() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let preferences = PreferencesController(checkInsertion: { false })
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    let application = NSApplication.shared
    let originalKeyWindow = application.keyWindow
    let panel = RecordingPanel(coordinator: coordinator) { Issue.record("Unexpected request to open Privacy") }
    #expect(!panel.canBecomeKey)
    #expect(!panel.canBecomeMain)
    #expect(panel.styleMask.contains(.nonactivatingPanel))
    let states: [Feedback.Display] = [
        .preparing, .recording, .processing, .message("Ready"), .copy("Copy text"),
        .copy("Paste sent. Check the destination before copying.", brief: true),
        .accessRequired(copy: false), .accessRequired(copy: true)
    ]
    for display in states {
        coordinator.feedback.present(display)
        if display == .recording {
            for index in 0..<Feedback.barCount {
                coordinator.feedback.update(level: Float(index % 6) / 8, elapsed: 7)
            }
        }
        panel.show(display)
        if display == .recording {
            let host = try #require(panel.contentView)
            try capture(host, name: "Recording")
        } else if case .copy(_, brief: true) = display {
            let host = try #require(panel.contentView)
            try capture(host, name: "PasteCheck")
        } else if case .accessRequired(let copy, _) = display {
            let host = try #require(panel.contentView)
            try capture(host, name: copy ? "InsertionAccess" : "CheckAccess")
        }
        #expect(panel.isVisible)
        #expect(!panel.isKeyWindow)
        #expect(application.keyWindow == originalKeyWindow)
    }
    try checkDestinations(panel, coordinator)
    panel.show(.hidden)
    #expect(!panel.isVisible)
    try coordinator.close()
}

@Test func feedbackAnnouncementsExplainAvailableActions() {
    #expect(Feedback.Display.hidden.announcement == nil)
    #expect(Feedback.Display.preparing.announcement == nil)
    #expect(Feedback.Display.recording.announcement?.contains("Escape") == true)
    #expect(Feedback.Display.processing.announcement == "Transcribing.")
    #expect(Feedback.Display.copy("Check the field.").announcement?.contains("Copy or Discard") == true)
    #expect(Feedback.Display.accessRequired(copy: false).announcement?.contains("Choose Access for setup.") == true)
    #expect(Feedback.Display.accessRequired(copy: true).announcement?.contains("Access, Copy or Discard") == true)
}

@MainActor private func checkDestinations(_ panel: RecordingPanel, _ coordinator: DictationCoordinator) throws {
    let originalKeyWindow = NSApplication.shared.keyWindow
    let targets: [(RecordingTarget, String)] = [
        (.delivery(.paste("Rex")), "Rex · Paste"),
        (.delivery(.insert("Visual Studio Code")), "Visual Studio Code · Insert"),
        (.delivery(.copyOnly), "Copy only"),
        (.practice, "Practice")
    ]
    for (target, label) in targets {
        let time = target == .delivery(.copyOnly) ? 53 : 17
        coordinator.feedback.beginRecording(target)
        for index in 0..<Feedback.barCount {
            coordinator.feedback.update(level: Float(index % 6) / 8, elapsed: time)
        }
        panel.show(.recording)
        let capsule = RecordingCapsule(coordinator: coordinator, openPrivacy: {})
        let host = NSHostingView(rootView: capsule.opaqueContent.padding(14))
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: panel.frame.size)
        try capture(host, name: label)
        #expect(coordinator.feedback.target?.label == label)
        #expect(NSApplication.shared.keyWindow == originalKeyWindow)
        #expect(!panel.isKeyWindow)
        coordinator.feedback.present(.processing)
        #expect(coordinator.feedback.target == nil)
    }
}

@MainActor @Test func typingAccessTracksTheRunningCopyWithoutReplayingText() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    var trusted = false
    let preferences = PreferencesController(checkInsertion: { trusted })
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    let feedback = coordinator.feedback
    var output = DictationOutput()
    let transcript = Transcript("Сохрани Swift", notice: "Check the transcript.")
    let pending = output.feedback(for: transcript, outcome: .accessRequired)
    #expect(pending == .accessRequired(copy: true, notice: "Check the transcript."))
    #expect(output.pending == "Сохрани Swift")
    feedback.present(pending)
    preferences.refreshInsertion()
    #expect(!preferences.allowsInsertion)
    #expect(feedback.display == pending)
    trusted = true
    await preferences.waitForInsertionAccess()
    #expect(preferences.allowsInsertion)
    #expect(
        feedback.display
            == .copy(
                "Typing access is on. Copy this result. Start a new dictation at your cursor. Check the transcript."
            ))
    #expect(coordinator.phase == .idle)
    #expect(output.pending == "Сохрани Swift")
    trusted = false
    preferences.refreshInsertion()
    #expect(!preferences.allowsInsertion)
    feedback.present(.accessRequired(copy: false))
    trusted = true
    preferences.refreshInsertion()
    #expect(
        feedback.display
            == .message("Typing access is on. Return to your text field and choose Check Editor again."))
    for state in [Feedback.Display.hidden, .recording, .copy("Check the field."), .message("Copied.")] {
        feedback.present(state)
        preferences.refreshInsertion()
        #expect(feedback.display == state)
    }
    try coordinator.close()
}

@MainActor @Test func onlyManualDeliveryRetainsTextAndExplainsTheFailure() {
    let result = Transcript("Test", notice: "Notice.")
    for outcome in [InsertionResult.inserted, .pastePosted] {
        var output = DictationOutput()
        let success = output.feedback(for: result, outcome: outcome)
        #expect(success == .message("Notice."))
        #expect(output.pending == nil)
        let silent = output.feedback(for: Transcript("Text"), outcome: outcome)
        #expect(silent == .hidden)
    }
    var output = DictationOutput()
    let blocked = output.feedback(for: result, outcome: .blocked)
    #expect(blocked == .message("Secure field detected. Dictation discarded."))
    #expect(output.pending == nil)
    let manual = output.feedback(for: result, outcome: .manual("Changed."))
    #expect(manual == .copy("Changed. Notice."))
    #expect(output.pending == "Test")
}

@MainActor @Test func unverifiedTerminalPastesKeepOneManualCopyWithABriefPrompt() {
    var output = DictationOutput()
    let result = Transcript("Check Swift", notice: "Check wording.")
    let brief = output.reviewPaste(result, brief: true)
    #expect(brief == .copy("Paste sent. Check the destination before copying. Check wording.", brief: true))
    #expect(brief.expires)
    #expect(brief.announcement?.contains("Copy or Discard") == true)
    #expect(output.pending == "Check Swift")
    #expect(output.start(UUID(), practice: false) { .manual })
    #expect(output.pending == nil)
    let persistent = output.reviewPaste(Transcript("Keep this"), brief: false)
    #expect(persistent == .copy("Couldn’t confirm the paste. Check the field before copying."))
    #expect(!persistent.expires)
    #expect(output.pending == "Keep this")
    #expect(Feedback.Display.message("Ready").expires)
    #expect(!Feedback.Display.hidden.expires)
}

@Test func typingPermissionNamesMatchTheSystemSettingsVersion() {
    #expect(TypingAccess.pane(major: 15, minor: 7) == "Accessibility")
    #expect(TypingAccess.pane(major: 26, minor: 4) == "Accessibility")
    #expect(TypingAccess.pane(major: 27, minor: 0) == "Device Control and Data Access")
    #expect(TypingAccess.pane(major: 27, minor: 2) == "Device Control and Data Access")
    #expect(TypingAccess.pane(major: 27, minor: 3) == "System & App Protection Override")
}
