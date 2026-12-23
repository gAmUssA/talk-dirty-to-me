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
    application.finishLaunching()
    let originalKeyWindow = application.keyWindow
    let panel = RecordingPanel(coordinator: coordinator) { Issue.record("Unexpected request to open Privacy") }
    defer { panel.show(.hidden) }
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
    let host = try #require(panel.contentView)
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)

    func check(_ target: RecordingTarget, label: String, at elapsed: Int, clock: String) throws {
        coordinator.feedback.beginRecording(target)
        for index in 0..<Feedback.barCount {
            coordinator.feedback.update(level: Float(index % 6) / 8, elapsed: elapsed)
        }
        panel.show(.recording)
        try capture(host, name: label)
        let destination = try #require(control("recording.destination", in: host))
        let value: String? = destination.accessibilityValue?()
        #expect(value == label)
        #expect(recordingValues(host).contains(clock))
        #expect(coordinator.feedback.target?.label == label)
        #expect(NSApplication.shared.keyWindow == originalKeyWindow)
        #expect(!panel.isKeyWindow)
        coordinator.feedback.present(.processing)
        #expect(coordinator.feedback.target == nil)
    }

    try check(.delivery(.paste("Rex")), label: "Rex · Paste", at: 17, clock: "Recording 17 seconds")
    try check(.delivery(.paste("Rex")), label: "Rex · Paste", at: 1, clock: "Recording 1 second")
    try check(.delivery(.paste("Claude")), label: "Claude · Paste", at: 12, clock: "Recording 12 seconds")
    try check(.delivery(.paste("Grok Bot")), label: "Grok Bot · Paste", at: 3, clock: "Recording 3 seconds")
    try check(.delivery(.paste("Code")), label: "Code · Paste", at: 8, clock: "Recording 8 seconds")
    try check(.delivery(.copyOnly), label: "Copy only", at: 59, clock: "1 second left")
    try check(
        .delivery(.insert("Visual Studio Code")), label: "Visual Studio Code · Insert",
        at: 49, clock: "Recording 49 seconds")
    try check(.delivery(.copyOnly), label: "Copy only", at: 53, clock: "7 seconds left")
    try check(.practice, label: "Practice", at: 50, clock: "10 seconds left")
}

@MainActor @Test func aSilentChannelKeepsTheDestinationAndCountdownVisible() throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture()
    let coordinator = fixture.coordinator
    let panel = RecordingPanel(coordinator: coordinator) { Issue.record("Unexpected privacy action") }
    defer {
        panel.show(.hidden)
        fixture.close()
    }
    let startingWindow = NSApp.keyWindow
    let host = try #require(panel.contentView)
    let warning = Feedback.silentInput("Multichannel USB recording interface", channel: 12)
    #expect(warning == "No signal · Channel 12\nMultichannel USB recording interface")
    coordinator.feedback.beginRecording(.delivery(.paste("Rex")))
    coordinator.feedback.update(level: 0, elapsed: 53, inputWarning: warning)
    panel.show(.recording)
    try capture(host, name: "silent-channel")
    let capsule = RecordingCapsule(coordinator: coordinator) { Issue.record("Unexpected privacy action") }
    let opaque = NSHostingView(rootView: capsule.opaqueContent.padding(14))
    opaque.frame = host.bounds
    try capture(opaque, name: "silent-channel-opaque")
    #expect(recordingValues(opaque).contains(warning))
    let status = try #require(control("recording.inputWarning", in: host))
    let destination = try #require(control("recording.destination", in: host))
    let statusText: String? = status.accessibilityValue?()
    let destinationText: String? = destination.accessibilityValue?()
    #expect(statusText == warning)
    #expect(destinationText == "Rex · Paste")
    #expect(recordingValues(host).contains("7 seconds left"))
    #expect(!panel.isKeyWindow && startingWindow == NSApp.keyWindow)
    coordinator.feedback.update(level: 0.3, elapsed: 54)
    try capture(host, name: "signal-restored")
    #expect(control("recording.inputWarning", in: host) == nil)
    #expect(recordingValues(host).contains("6 seconds left"))
}

@MainActor private func recordingValues(_ element: AnyObject) -> [String] {
    var values = [String]()
    if element.accessibilityRole?() == .staticText, let value: String = element.accessibilityValue?() {
        values.append(value)
    }
    for child in element.accessibilityChildren?() ?? [] {
        values += recordingValues(child as AnyObject)
    }
    return values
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
    #expect(blocked == .message("Dictation discarded because the destination could no longer be verified."))
    #expect(output.pending == nil)
    let manual = output.feedback(for: result, outcome: .manual("Changed."))
    #expect(manual == .copy("Changed. Notice."))
    #expect(output.pending == "Test")
}

@MainActor @Test func unverifiedEditorPastesKeepOneManualCopyWithTheAppropriatePrompt() throws {
    var output = DictationOutput()
    let result = Transcript("Check Swift", notice: "Check wording.")
    let check = output.reviewPaste(result, issue: .checkPaste, terminalPane: false)
    let brief = try #require(check)
    #expect(brief == .copy("Paste sent. Check the destination before copying. Check wording.", brief: true))
    #expect(brief.expires)
    #expect(brief.announcement?.contains("Copy or Discard") == true)
    #expect(output.pending == "Check Swift")
    #expect(output.pasteReminder == "Paste sent. Check the original field first.")
    #expect(output.start(UUID(), practice: false) { .manual })
    #expect(output.pending == nil)
    let uncertain = output.reviewPaste(Transcript("Keep this"), issue: .unconfirmed, terminalPane: false)
    let persistent = try #require(uncertain)
    #expect(persistent == .copy("Couldn’t confirm the paste. Check the field before copying."))
    #expect(!persistent.expires)
    #expect(output.pending == "Keep this")
    #expect(Feedback.Display.message("Ready").expires)
    #expect(!Feedback.Display.hidden.expires)
}

@MainActor @Test func terminalReviewKeepsCopyWithoutReopeningThePanel() throws {
    let consent = UUID()
    var output = DictationOutput()
    for notice in [nil, "Check wording."] {
        let result = Transcript("Проверь Swift", notice: notice)
        let initial = output.feedback(for: result, outcome: .pastePosted, consent: consent)
        #expect(initial == (notice.map(Feedback.Display.message) ?? .hidden))
        let update = output.reviewPaste(result, issue: .checkPaste, terminalPane: true, consent: consent)
        #expect(update == nil)
        #expect(output.pending == "Проверь Swift")
        #expect(output.pasteReminder == "Paste sent. Check the original pane first.")
        let copied = try output.copyPending { #expect($0 == "Проверь Swift") }
        #expect(copied?.consent == consent)
        #expect(output.pending == nil)
        #expect(output.pasteReminder == nil)
    }
}

@MainActor @Test func terminalFocusChangesAndClipboardErrorsRemainVisible() throws {
    var output = DictationOutput()
    let result = Transcript("Review this")
    let warning = output.reviewPaste(result, issue: .clipboard("Restore failed."), terminalPane: true)
    #expect(warning == .message("Restore failed."))
    #expect(output.pending == nil)
    let redraw = output.reviewPaste(result, issue: .checkPaste, terminalPane: true)
    #expect(redraw == nil)
    #expect(output.pending == "Review this")
    output.discardPending()
    let moved = output.reviewPaste(result, issue: .unconfirmed, terminalPane: true)
    let changed = try #require(moved)
    #expect(changed == .copy("Paste sent. Check the original pane before copying.", brief: true))
    #expect(changed.expires)
    #expect(changed.announcement?.contains("Copy or Discard") == true)
    #expect(output.pending == "Review this")
    let error = output.reviewPaste(Transcript("Other"), issue: .clipboard("Restore failed."), terminalPane: true)
    #expect(error == nil)
    #expect(output.pending == "Review this")
}

@Test func typingPermissionNamesMatchTheSystemSettingsVersion() {
    #expect(TypingAccess.pane(major: 15, minor: 7) == "Accessibility")
    #expect(TypingAccess.pane(major: 26, minor: 4) == "Accessibility")
    #expect(TypingAccess.pane(major: 27, minor: 0) == "Device Control and Data Access")
    #expect(TypingAccess.pane(major: 27, minor: 2) == "Device Control and Data Access")
    #expect(TypingAccess.pane(major: 27, minor: 3) == "System & App Protection Override")
}
