import AppKit
import DictationKit
import Testing

private let system = OperatingSystemVersion(majorVersion: 26, minorVersion: 1, patchVersion: 2)
private let privateLabel = "PRIVATE https://example.invalid/secret\n/Users/Private/"

@Test func editorReportUsesOnlyFixedFactsAndNumericVersions() {
    let check = EditorDiagnostic.ready(.terminal, .paste, rangeOmitted: true, secureInput: true)
    let review = EditorReview(check, application: privateLabel)
    #expect(review.localEditor == privateLabel + " · Terminal pane")
    #expect(!review.report.contains("PRIVATE"))
    #expect(!review.announcement.contains("PRIVATE"))
    #expect(review.guidance.contains("Return"))
    #expect(
        EditorReport.text(for: check, version: "0.1.1", build: "47", system: system) == """
            Talk Dirty to Me 0.1.1 (47) · macOS 26.1.2
            Planned delivery · Temporary paste
            Editor · Terminal pane
            Selection · Range omitted
            Secure Input · On
            """)
    let denied = EditorReview(.protectedField, application: privateLabel)
    #expect(denied.localEditor == nil)
    #expect(!denied.offersPrivacy)
    let upperBound = EditorReport.text(for: check, version: "1234.5678.9000", build: "999999999", system: system)
    #expect(upperBound.hasPrefix("Talk Dirty to Me 1234.5678.9000 (999999999) · macOS 26.1.2\n"))
    let invalid: [String?] = [nil, "", privateLabel, "0.1.1\n", "１２", "1234567890", "01.1.1", "0.0.0", "01", "0"]
    for value in invalid {
        let expected = """
            Talk Dirty to Me (development) · macOS 26.1.2
            Delivery · Recording blocked
            Reason · Protected field
            """
        #expect(EditorReport.text(for: .protectedField, version: value, build: "1", system: system) == expected)
        #expect(EditorReport.text(for: .protectedField, version: "0.1.1", build: value, system: system) == expected)
    }
}

@Test func aMissingBrowserControlExplainsHowToRecheckWithoutIdentifyingThePage() {
    let review = EditorReview(.unavailable(.browser), application: "PRIVATE")
    #expect(review.title == "No focused control in this window")
    #expect(review.guidance.contains("Check Again"))
    #expect(!review.report.contains("PRIVATE"))
    #expect(!review.report.contains("Planned delivery"))
}

@Test(arguments: ["ChatGPT", "Claude", "Grok Bot", "Visual Studio Code"])
func webEditorReportExplainsThePasteChoiceWithoutSharingTheAppName(_ app: String) {
    let review = EditorReview(.ready(.web, .paste, rangeOmitted: false, secureInput: false), application: app)
    #expect(review.localEditor == app + " · Web editor")
    #expect(review.title == "Temporary paste")
    #expect(review.guidance.contains("clipboard"))
    #expect(
        review.report.split(separator: "\n").dropFirst() == [
            "Planned delivery · Temporary paste", "Editor · Web editor", "Selection · Single range",
            "Secure Input · Off"
        ])
    #expect(!review.report.contains(app))
    let direct = EditorReview(.ready(.web, .insert, rangeOmitted: false, secureInput: false))
    #expect(direct.report.contains("Planned delivery · Direct insertion"))
    #expect(direct.guidance.contains("try"))
    let disabled = EditorReview(.ready(.web, .copy, rangeOmitted: false, secureInput: false))
    #expect(disabled.title == "Copy only")
    #expect(disabled.report.contains("Planned delivery · Copy only"))
    #expect(disabled.offersPrivacy)
    #expect(disabled.guidance.contains("Copy after dictating"))
}

@Test func aVisibleCursorCanOutrunEditorDetection() {
    let review = EditorReview(.unavailable(.focus), application: privateLabel)
    #expect(review.title == "Couldn’t identify the editor")
    #expect(review.guidance.contains("cursor is visible"))
    #expect(review.announcement.contains("Check Again"))
    #expect(!review.report.contains(privateLabel))
    #expect(!review.needsAccess)
}

@Test func editorReviewExplainsEachRestrictionWithoutSuggestingCopyForBlockedControls() {
    let issues: [EditorIssue] = [.accessibility, .focus, .changed, .readOnly, .selection, .inaccessible]
    var explanations: Set<String> = []
    for issue in issues {
        let review = EditorReview(.unavailable(issue), application: privateLabel)
        #expect(review.localEditor == nil)
        #expect(review.offersPrivacy == (issue == .accessibility))
        #expect(review.report.contains("Delivery · Copy only"))
        #expect(review.report.contains("Reason · " + review.title))
        #expect(explanations.insert(review.guidance).inserted)
    }
    let restrictions: [EditorDiagnostic.Restriction] =
        [.signalChanged, .window, .nonstandard]
        + issues.map { .unavailable($0) }
    for reason in restrictions {
        let blocked = EditorReview(.unverified(reason), application: privateLabel)
        #expect(blocked.localEditor == nil)
        #expect(blocked.offersPrivacy == (reason == .unavailable(.accessibility)))
        #expect(!blocked.guidance.localizedCaseInsensitiveContains("copy a dictation"))
        #expect(blocked.report.contains("Delivery · Recording blocked"))
        #expect(!blocked.report.contains("PRIVATE"))
        #expect(blocked.report.contains(reason == .signalChanged ? "Changed during check" : "Secure Input · On"))
        #expect(explanations.insert(blocked.guidance).inserted)
    }
    let fields: [EditorDiagnostic.Field] = [.terminal, .web, .search, .textField, .textArea, .comboBox, .custom]
    for field in fields {
        let disabled = EditorReview(.ready(field, .copy, rangeOmitted: false, secureInput: false))
        #expect(disabled.offersPrivacy)
        #expect(disabled.report.contains("Reason · Temporary paste is off"))
        #expect(disabled.report.contains("Secure Input · Off"))
        let enabled = EditorReview(.ready(field, .paste, rangeOmitted: false, secureInput: true))
        #expect(!enabled.offersPrivacy)
        #expect(!enabled.report.contains("Reason"))
        #expect(enabled.report.contains("Selection · Single range"))
    }
}

@MainActor @Test func failedEditorReportCopyStaysOpenForRetryAndRejectsStaleActions() {
    enum Failure: Error { case privateDetail }
    let feedback = Feedback()
    let review = EditorReview(.unavailable(.focus))
    feedback.present(.editor(review))
    feedback.copyReport(review.id) { _ in Issue.record("Must review before copying") }
    feedback.toggleReport(review.id)
    feedback.copyReport(review.id) { _ in throw Failure.privateDetail }
    #expect(feedback.editorReview?.copyState == .failed)
    #expect(feedback.editorReview?.expanded == true)
    #expect(feedback.display.announcement?.contains("Try again") == true)
    feedback.copyReport(review.id) { text in #expect(text == review.report) }
    #expect(feedback.editorReview?.copyState == .copied)
    let replacement = EditorReview(.unavailable(.focus))
    feedback.present(.editor(replacement))
    feedback.toggleReport(review.id)
    #expect(feedback.editorReview == replacement)
    feedback.toggleReport(replacement.id)
    feedback.copyReport(review.id) { _ in Issue.record("A stale action copied a new report") }
    feedback.dismissEditor(review.id)
    #expect(feedback.editorReview?.id == replacement.id)
    feedback.present(.recording)
    feedback.dismissEditor(replacement.id)
    feedback.copyReport(replacement.id) { _ in Issue.record("Report outlived the editor check") }
    #expect(feedback.display == .recording)
}

@MainActor @Test func editorReportMenuPreservesPendingTextCopyLastAndHistory() async throws {
    let storage = HistoryFixture()
    defer { storage.cleanup() }
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("PRIVATE pending text"), outcome: .accessRequired)
    let fixture = try GuideFixture(checkInsertion: { true }, output: output, historyFixture: storage)
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    coordinator.history.enable(.hour)
    await coordinator.history.waitForUpdates()
    coordinator.last.setEnabled(true)
    coordinator.last.remember("PRIVATE last", consent: coordinator.last.consent)
    let board = storage.board
    try #require(board.setString("PRIVATE clipboard", forType: .string))
    let generation = board.changeCount
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let menu = status.menu
    func choose(_ title: String) throws {
        let index = menu.indexOfItem(withTitle: title)
        try #require(index >= 0)
        menu.performActionForItem(at: index)
        status.menuNeedsUpdate(menu)
    }
    let review = EditorReview(
        .ready(.web, .paste, rangeOmitted: false, secureInput: true), application: privateLabel)
    #expect(menu.item(withTitle: "Review Report") == nil)
    coordinator.feedback.present(.editor(review))
    status.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Copy Editor Report") == nil)
    coordinator.copyEditorReport(review.id)
    try choose("Review Report")
    #expect(board.changeCount == generation)
    try choose("Copy Editor Report")
    #expect(board.string(forType: .string) == review.report)
    #expect(!review.report.contains("PRIVATE"))
    #expect(coordinator.feedback.editorReview?.copyState == .copied)
    try choose("Hide Report")
    try choose("Dismiss Editor Check")
    #expect(coordinator.feedback.display == .hidden)
    #expect(menu.item(withTitle: "Review Report") == nil)
    #expect(coordinator.output.pending == "PRIVATE pending text")
    let copied = try coordinator.last.copy { text in #expect(text == "PRIVATE last") }
    #expect(copied)
    await coordinator.history.waitForUpdates()
    #expect(coordinator.history.matching("").isEmpty)
    try choose("Copy Text")
    #expect(board.string(forType: .string) == "PRIVATE pending text")
    #expect(coordinator.output.pending == nil)
}

@MainActor private func mountEditorPanel(_ panel: RecordingPanel, name: String) async throws -> NSView {
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)
    await Task.yield()
    let host = try #require(panel.contentView)
    try capture(host, name: name)
    return host
}

@MainActor @Test func editorPanelPreviewsWhatItCopiesWithoutTakingFocus() async throws {
    NSApplication.shared.finishLaunching()
    let storage = HistoryFixture()
    defer { storage.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: storage)
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let original = NSApp.keyWindow
    var privacy = 0
    let panel = RecordingPanel(coordinator: coordinator) { privacy += 1 }
    defer { panel.show(.hidden) }
    coordinator.feedback.changed = { [weak panel] in panel?.show($0) }
    let review = EditorReview(.ready(.terminal, .paste, rangeOmitted: true, secureInput: true), application: "Rex")
    let board = storage.board
    try #require(board.setString("Original", forType: .string))
    let generation = board.changeCount
    panel.appearance = NSAppearance(named: .aqua)
    coordinator.feedback.present(.editor(review))
    let host = try await mountEditorPanel(panel, name: "EditorSummary")
    #expect(panel.isVisible && !panel.isKeyWindow)
    #expect(!coordinator.feedback.display.expires)
    #expect(control("editor.copy", in: host) == nil)
    #expect(control("editor.privacy", in: host) == nil)
    try await pressTestButton("editor.review", in: host)
    try capture(host, name: "EditorReport")
    let preview = try #require(control("editor.preview", in: host))
    let displayed: String? = preview.accessibilityValue?()
    #expect(displayed == review.report)
    #expect(control("editor.recheck", in: host) != nil)
    #expect(board.changeCount == generation)
    try await pressTestButton("editor.copy", in: host)
    #expect(board.string(forType: .string) == review.report)
    #expect(coordinator.feedback.editorReview?.copyState == .copied)
    #expect(coordinator.feedback.display.announcement?.contains("Report copied") == true)
    try await pressTestButton("editor.dismiss", in: host)
    #expect(!panel.isVisible)
    #expect(coordinator.feedback.display == .hidden)
    #expect(board.string(forType: .string) == review.report)
    #expect(NSApp.keyWindow == original)
    #expect(privacy == 0)
}

@MainActor @Test func editorPanelExplainsAccessAndPreservesThePendingCopyOnGrant() async throws {
    NSApplication.shared.finishLaunching()
    let storage = HistoryFixture()
    defer { storage.cleanup() }
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("Keep me"), outcome: .accessRequired)
    var granted = false
    let fixture = try GuideFixture(checkInsertion: { granted }, output: output, historyFixture: storage)
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    var openedPrivacy = false
    let panel = RecordingPanel(coordinator: coordinator) { openedPrivacy = true }
    defer { panel.show(.hidden) }
    panel.appearance = NSAppearance(named: .darkAqua)
    coordinator.feedback.changed = { [weak panel] in panel?.show($0) }
    let generation = storage.board.changeCount
    let review = EditorReview(.unverified(.unavailable(.accessibility)))
    coordinator.feedback.present(.editor(review))
    let host = try await mountEditorPanel(panel, name: "EditorAccess")
    try await pressTestButton("editor.review", in: host)
    try capture(host, name: "EditorBlocked")
    try await pressTestButton("editor.privacy", in: host)
    #expect(openedPrivacy)
    #expect(coordinator.feedback.editorReview?.expanded == true)
    granted = true
    coordinator.preferences.refreshInsertion()
    #expect(coordinator.output.pending == "Keep me")
    guard case .copy = coordinator.feedback.display else {
        Issue.record("Granting permission should restore the pending copy action")
        return
    }
    #expect(storage.board.changeCount == generation)
}
