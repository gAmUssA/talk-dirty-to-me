import AppKit
import DictationKit
import Testing

@MainActor @Test func signalWarningIsLocalToTheActiveRecordingAndAnnouncedOnce() {
    let feedback = Feedback()
    var messages: [String] = []
    feedback.announceInput = { messages.append($0) }
    let warning = Feedback.silentInput("Test input", channel: 2)
    #expect(warning == "No signal · Channel 2\nTest input")
    feedback.update(level: 0, elapsed: 3, inputWarning: warning)
    #expect(feedback.inputWarning == nil)
    feedback.beginRecording(.practice)
    feedback.update(level: 0, elapsed: 3, inputWarning: warning)
    feedback.update(level: 0, elapsed: 4, inputWarning: warning)
    #expect(feedback.inputWarning == warning)
    #expect(messages == [warning])
    #expect(feedback.target == .practice)
    feedback.update(level: 0.02, elapsed: 5)
    #expect(feedback.inputWarning == nil)
    feedback.update(level: 0, elapsed: 8, inputWarning: warning)
    #expect(messages == [warning, warning])
    feedback.present(.processing)
    #expect(feedback.inputWarning == nil)
}

@MainActor @Test func recordingTargetAndFinalCountdownUseTheCurrentRequest() {
    let feedback = Feedback()
    var output = DictationOutput()
    #expect(output.recordingTarget(allowPaste: true) == nil)
    let request = UUID()
    #expect(output.start(request, practice: true) { .secure })
    #expect(output.recordingTarget(allowPaste: true) == .practice)
    output.end(request, display: .hidden)
    #expect(output.start(UUID(), practice: false) { .unavailable(.accessibility) })
    #expect(output.recordingTarget(allowPaste: true) == .delivery(.copyOnly))
    #expect(RecordingTarget.delivery(.insert(nil)).label == "Insert")
    #expect(RecordingTarget.delivery(.paste(nil)).label == "Paste")
    #expect(RecordingTarget.delivery(.blocked).symbol == "lock")
    var warnings: [Int] = []
    feedback.timeWarning = { warnings.append($0) }
    feedback.beginRecording(.delivery(.paste("Rex")))
    feedback.update(level: 0, elapsed: 49)
    #expect(feedback.remaining == nil)
    feedback.update(level: 0, elapsed: 50)
    #expect(feedback.remaining == 10)
    feedback.update(level: 0, elapsed: 59)
    #expect(feedback.remaining == 1)
    #expect(warnings == [10])
    feedback.present(.hidden)
    #expect(feedback.remaining == nil)
    #expect(feedback.target == nil)
}

@MainActor @Test func pendingCopySurvivesAClipboardFailureAndClearsAfterSuccess() throws {
    enum BoundaryError: Error { case rejected }
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("Проверь Swift"), outcome: .accessRequired)
    #expect(throws: BoundaryError.rejected) {
        try output.copyPending { _ in throw BoundaryError.rejected }
    }
    #expect(output.pending == "Проверь Swift")
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try output.copyPending { text in
        try #require(board.setString(text, forType: .string))
    }
    #expect(board.string(forType: .string) == "Проверь Swift")
    #expect(output.pending == nil)
    try output.copyPending { _ in Issue.record("There is no second result to copy") }
}

@MainActor @Test func menuKeepsCheckEditorAndDiscardTextSeparateFromDismissal() throws {
    _ = NSApplication.shared
    let domain = "pending-menu-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let preferences = PreferencesController(store: PreferenceStore(defaults), checkInsertion: { false })
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("First draft"), outcome: .accessRequired)
    let coordinator = DictationCoordinator(preferences: preferences, library: library, output: output)
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let menu = status.menu
    #expect(menu.item(withTitle: "Copy Text")?.isEnabled == true)
    #expect(menu.item(withTitle: "Check Editor")?.isEnabled == true)
    coordinator.feedback.present(.message("Microphone disconnected."))
    coordinator.discard()
    #expect(coordinator.output.pending == "First draft")
    #expect(coordinator.canCopy)
    let index = menu.indexOfItem(withTitle: "Discard Text")
    try #require(index >= 0)
    menu.performActionForItem(at: index)
    #expect(coordinator.output.pending == nil)
    status.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Copy Text") == nil)
    #expect(menu.item(withTitle: "Check Editor")?.isEnabled == true)
    try coordinator.close()
}

@MainActor @Test func blockedAttemptPreservesThePreviousPendingResult() {
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("Please keep this."), outcome: .accessRequired)
    #expect(!output.start(UUID(), practice: false) { .secure })
    #expect(output.pending == "Please keep this.")
    #expect(!output.start(UUID(), practice: false) { .unverifiedSecureInput })
    #expect(output.pending == "Please keep this.")
}

@MainActor @Test func menuWarnsAboutAnUncertainPasteWithoutExposingTheText() throws {
    var output = DictationOutput()
    let result = output.reviewPaste(Transcript("Private text"), issue: .checkPaste, terminalPane: true)
    #expect(result == nil)
    let fixture = try GuideFixture(checkInsertion: { true }, output: output)
    defer { fixture.close() }
    let status = StatusMenu(coordinator: fixture.coordinator)
    defer { status.close() }
    let copy = try #require(status.menu.item(withTitle: "Copy Text"))
    #expect(copy.subtitle == "Paste sent. Check the original pane first.")
    #expect(fixture.coordinator.feedback.display == .hidden)
    fixture.coordinator.discardText()
    status.menuNeedsUpdate(status.menu)
    #expect(status.menu.item(withTitle: "Copy Text") == nil)
}

@MainActor @Test func interruptedRecordingRestoresThePreviousResultOnlyForItsOwnRequest() {
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("Проверь Swift"), outcome: .accessRequired)
    for display in [Feedback.Display.hidden, .message("Microphone disconnected.")] {
        let id = UUID()
        #expect(output.start(id, practice: false) { .manual })
        #expect(output.pending == nil)
        output.end(UUID(), display: .hidden)
        #expect(output.pending == nil)
        output.end(id, display: display)
        #expect(output.pending == "Проверь Swift")
    }
}

@MainActor @Test func finishedRecordingReplacesPendingTextOnlyWithANewUsableResult() {
    for outcome in [InsertionResult.blocked, .manual("Copy."), .accessRequired, .inserted, .pastePosted] {
        var output = DictationOutput()
        _ = output.feedback(for: Transcript("Previous"), outcome: .accessRequired)
        let id = UUID()
        #expect(output.start(id, practice: false) { .manual })
        let result = Transcript("New")
        let display = output.feedback(for: result, outcome: outcome)
        output.end(id, display: display)
        switch outcome {
        case .blocked: #expect(output.pending == "Previous")
        case .accessRequired, .manual: #expect(output.pending == "New")
        case .inserted, .pastePosted: #expect(output.pending == nil)
        }
    }
}
