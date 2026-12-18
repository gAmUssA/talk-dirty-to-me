import AppKit
import DictationKit
import Testing

@MainActor @Test func gigaAMDevOffersSeparateDownloadsAndPreservesTheBilingualChoice() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    navigation.move(to: .speech)
    let view = try await showTestWindow(fixture)
    #expect(preferences.value.speech == .qwen17)
    preferences.set(\.language, .english)
    for engine in [SpeechEngine.gigaamDev, .gigaamDev10K] {
        navigation.openGuide()
        navigation.move(to: .speech)
        preferences.set(\.speech, engine)
        await Task.yield()
        try capture(view, name: "\(engine.rawValue)-setup")
        let download = try #require(control("setup.download", in: view))
        let size = ByteCountFormatter.string(fromByteCount: 255_076_352, countStyle: .file)
        #expect(download.accessibilityLabel?() == "Download \(size)")
        #expect(download.isAccessibilityEnabled?() == true)
        #expect(control("speech.gigaamLanguage", in: view) == nil)
        #expect(control("setup.language", in: view) == nil)
        #expect(preferences.value.speechLanguageLabel == "Russian + English")
        #expect(preferences.value.language == .automatic)
        #expect(preferences.saveProfile(named: engine.name))
        #expect(preferences.value.activeProfile?.summary == "\(engine.name) · Natural")
        navigation.inspect(.models)
        await Task.yield()
        try capture(view, name: "\(engine.rawValue)-settings")
        #expect(control("speech.gigaamLanguage", in: view) == nil)
        let useGeneral = try #require(control("speech.selectGigaAM", in: view))
        #expect(useGeneral.accessibilityLabel?() == "Use Multilingual v2")
    }
    try await verifySeparateDownloads(fixture, in: view)
    preferences.set(\.speech, .gigaam)
    #expect(preferences.value.language == .english)
    preferences.set(\.speech, .gigaamDev)
    navigation.inspect(.models)
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    try await pressTestButton("speech.selectGigaAM", in: view)
    #expect(control("speech.gigaamLanguage", in: view) != nil)
    let restored = try PreferenceStore(fixture.defaults).load()
    #expect(restored.speech == .gigaam)
    #expect(restored.language == .automatic)
    #expect(restored.profiles?.entries.map(\.speech) == [.gigaamDev, .gigaamDev10K])
}

@MainActor private func verifySeparateDownloads(_ fixture: GuideFixture, in view: NSView) async throws {
    fixture.settings.navigation.inspect(.storage)
    await Task.yield()
    try capture(view, name: "GigaAM-Dev-storage")
    for id in [ModelID.gigaam, .gigaamDev, .gigaamDev10K] {
        let button = try #require(control("storage.download.\(id.rawValue)", in: view))
        #expect(button.accessibilityLabel?() == "Download \(id.name)")
        #expect(button.isAccessibilityEnabled?() == true)
    }
    #expect(fixture.coordinator.library.installed.isEmpty)
    #expect(!fixture.coordinator.library.modifying)
}

@MainActor @Test(arguments: [SpeechEngine.gigaamDev, .gigaamDev10K])
func gigaAMDevProfilesRequireTheirOwnDownload(engine: SpeechEngine) async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let settings = coordinator.preferences
    let store = try #require(coordinator.library.manager?.store)
    let id = try #require(engine.model)
    let other: SpeechEngine = engine == .gigaamDev ? .gigaamDev10K : .gigaamDev
    let name = engine == .gigaamDev ? "GigaAM-Dev-Q8_0.gguf" : "GigaAM-Dev-10K-Q8_0.gguf"
    let folder = store.directory(id)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    // Profile selection checks the inventory. The decoder never receives this sparse file.
    let file = folder.appending(path: name)
    try Data().write(to: file)
    let sparse = try FileHandle(forWritingTo: file)
    try sparse.truncate(atOffset: 255_076_352)
    try sparse.close()
    settings.set(\.speech, engine)
    try #require(settings.saveProfile(named: "Installed"))
    let available = try #require(settings.value.activeProfile)
    settings.set(\.speech, other)
    try #require(settings.saveProfile(named: "Missing"))
    let absent = try #require(settings.value.activeProfile)
    #expect(await coordinator.selectProfile(available) == .selected)
    let before = settings.value
    #expect(before.speech == engine)
    #expect(await coordinator.selectProfile(absent) == .needsModel)
    #expect(settings.issue?.contains(other.name) == true)
    #expect(settings.value == before)
    #expect(try PreferenceStore(fixture.defaults).load() == before)
    #expect(coordinator.library.installed == [id])
    #expect(!coordinator.library.modifying)
}
