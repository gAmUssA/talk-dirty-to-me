import AppKit
import DictationKit
import SwiftUI
import Testing

@Test(arguments: [false, true]) func setupCountsOnlySpeechAndMicrophone(typing: Bool) {
    let missing = SetupReadiness(speech: false, microphone: false, insertion: typing)
    #expect(missing.count == 0)
    #expect(missing.title == "Dictation setup")
    for speech in [false, true] {
        let partial = SetupReadiness(speech: speech, microphone: !speech, insertion: typing)
        #expect(partial.count == 1)
        #expect(partial.title == "Dictation setup")
    }
    let ready = SetupReadiness(speech: true, microphone: true, insertion: typing)
    #expect(ready.count == 2)
    #expect(ready.title == (typing ? "Ready to dictate" : "Ready to dictate with Copy"))
}

@MainActor @Test func overviewCanInspectOptionalTypingWithoutRequestingPermission() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let navigation = fixture.settings.navigation
    let view = try await showTestWindow(fixture)
    try capture(view, name: "Overview-checklist")
    let title = try #require(control("overview.readiness", in: view))
    #expect(title.accessibilityLabel?() == "Dictation setup")
    try await pressTestButton("overview.typing", in: view)
    #expect(navigation.page == .privacy)
    #expect(!coordinator.preferences.allowsInsertion)
    navigation.page = .overview
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    try await pressTestButton("overview.speech", in: view)
    #expect(navigation.page == .storage)
    #expect(!coordinator.library.modifying)
}

@MainActor @Test func historyDisplaysRelativeAgeAndKeepsExactDatesAvailable() async throws {
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.enable(.hour)
    await history.waitForUpdates()
    history.remember("An isolated draft.", receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    let entry = try #require(history.matching("").first)
    let created = entry.createdAt
    let expires = entry.expiresAt
    #expect(HistoryTimestamp(entry: entry, referenceDate: created.addingTimeInterval(59)).relative == "Just now")
    sample.time.addTimeInterval(360)
    let expected = HistoryTimestamp(entry: entry, referenceDate: sample.time).relative
    #expect(expected != "Just now")
    fixture.settings.navigation.page = .history
    let view = try await showTestWindow(fixture)
    let stamp = try #require(control("history.timestamp", in: view))
    let relative: String? = stamp.accessibilityValue?()
    #expect(relative == expected)
    let label = try #require(stamp.accessibilityLabel?())
    #expect(label.contains(created.formatted(date: .abbreviated, time: .shortened)))
    #expect(label.contains(expires.formatted(date: .abbreviated, time: .shortened)))
    #expect(history.matching("").first == entry)
    #expect(sample.board.string(forType: .string) == nil)
    try await history.finish()
}

@MainActor @Test(arguments: [false, true]) func installNoticeOnlyReviewsWhenRequested(review: Bool) async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    var dismissed = false
    var reviewed = false
    let notice = InstallationNotice(model: .gigaamDev10K) {
        dismissed = true
    } review: {
        reviewed = true
    }
    let view = NSHostingView(rootView: notice.frame(width: 540))
    fixture.settings.window.contentView = view
    fixture.settings.window.orderFront(nil)
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    try await pressTestButton(review ? "installation.review" : "installation.dismiss", in: view)
    #expect(dismissed)
    #expect(reviewed == review)
}

@MainActor @Test func modelSettingsKeepPauseAvailableOutsideTheChooser() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let library = coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: Int(store.catalog.bytes(.gigaamDev)), current: true)
    fixture.settings.navigation.page = .models
    let view = try await showTestWindow(fixture)
    let before = coordinator.preferences.value
    let partial = try #require(library.paused(.gigaamDev))
    library.install(.gigaamDev, preferences: before)
    view.layoutSubtreeIfNeeded()
    let pause = try #require(control("settings.pauseDownload", in: view))
    #expect(pause.isAccessibilityEnabled?() == true)
    try #require(pause.accessibilityPerformPress?() == true)
    await library.waitForUnload()
    #expect(library.download == nil)
    #expect(library.recentInstall == nil)
    #expect(library.paused(.gigaamDev) == partial)
    #expect(coordinator.preferences.value == before)
}
