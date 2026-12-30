import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor private func showChooser(
    _ fixture: GuideFixture, in view: NSView, from id: String
) async throws -> NSView {
    try await pressTestButton(id, in: view)
    let window = fixture.settings.window
    let deadline = ContinuousClock.now + .seconds(6)
    while window.attachedSheet?.contentView == nil && ContinuousClock.now < deadline {
        await Task.yield()
    }
    let sheet = try #require(window.attachedSheet?.contentView)
    sheet.layoutSubtreeIfNeeded()
    sheet.displayIfNeeded()
    return sheet
}

@MainActor @Test(arguments: [false, true])
func compareSpeechModelsKeepsSelectionAndDownloadsSeparate(inSetup: Bool) async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    preferences.set(\.text, .qwen)
    let before = preferences.value
    let navigation = fixture.settings.navigation
    navigation.page = inSetup ? .setup : .models
    if inSetup { navigation.move(to: .speech) }
    fixture.settings.window.appearance = NSAppearance(named: inSetup ? .aqua : .darkAqua)
    let view = try await showTestWindow(fixture)
    let sheet = try await showChooser(fixture, in: view, from: inSetup ? "setup.model" : "models.compare")
    try capture(sheet, name: inSetup ? "SpeechModels-light" : "SpeechModels-dark")
    #expect(preferences.value == before)
    #expect(navigation.comparingModels)
    for engine in SpeechEngine.allCases {
        let select = try #require(control("chooser.select.\(engine.id)", in: sheet))
        #expect(select.accessibilityLabel?() == engine.name)
        #expect(select.isAccessibilitySelected?() == (engine == before.speech))
        let description: String? = select.accessibilityValue?()
        let hint = try #require(description)
        #expect(hint.contains(engine.purpose))
        if let model = engine.model {
            let catalog = try ModelCatalog()
            let size = ByteCountFormatter.string(fromByteCount: catalog.bytes(model), countStyle: .file)
            #expect(hint.contains(size))
            let button = try #require(control("chooser.download.\(engine.id)", in: sheet))
            #expect(button.accessibilityLabel?() == "Download \(engine.name)")
            #expect(button.isAccessibilityEnabled?() == true)
        }
    }
    try await pressTestButton("chooser.select.gigaam-dev", in: sheet)
    #expect(!navigation.comparingModels)
    var expected = before
    expected.speech = .gigaamDev
    #expect(preferences.value == expected)
    #expect(try PreferenceStore(fixture.defaults).load() == expected)
    #expect(fixture.coordinator.library.transferring == nil)
}

@MainActor @Test func chooserStorageKeepsTheSetupReturnPath() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    navigation.move(to: .speech)
    let view = try await showTestWindow(fixture)
    let sheet = try await showChooser(fixture, in: view, from: "setup.model")
    try await pressTestButton("chooser.storage", in: sheet)
    #expect(navigation.page == .storage)
    #expect(!navigation.comparingModels)
    #expect(navigation.returnToGuide)
    #expect(navigation.step == .speech)
}

@MainActor @Test func escapeClosesTheChooserWithoutChangingTheModel() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    fixture.settings.navigation.page = .models
    let original = fixture.coordinator.preferences.value
    let view = try await showTestWindow(fixture)
    let sheet = try await showChooser(fixture, in: view, from: "models.compare")
    let window = try #require(sheet.window)
    let escape = try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false,
            keyCode: 53))
    try #require(window.performKeyEquivalent(with: escape))
    await Task.yield()
    #expect(!fixture.settings.navigation.comparingModels)
    #expect(fixture.coordinator.preferences.value == original)
}

@MainActor @Test func installedModelAndSelectedModelHaveIndependentStates() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    let folder = store.directory(.gigaamDev)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    let path = folder.appending(path: "GigaAM-Dev-Q8_0.gguf")
    try Data().write(to: path)
    let weights = try FileHandle(forWritingTo: path)
    try weights.truncate(atOffset: UInt64(store.catalog.bytes(.gigaamDev)))
    try weights.close()
    fixture.settings.navigation.page = .models
    let view = try await showTestWindow(fixture)
    let sheet = try await showChooser(fixture, in: view, from: "models.compare")
    try capture(sheet, name: "SpeechModels-installed")
    let label = try #require(control("chooser.status.gigaam-dev", in: sheet))
    let status: String? = label.accessibilityValue?()
    #expect(status == "Installed")
    #expect(control("chooser.download.gigaam-dev", in: sheet) == nil)
    #expect(control("chooser.select.gigaam-dev", in: sheet)?.isAccessibilitySelected?() == false)
    try await pressTestButton("chooser.done", in: sheet)
    #expect(!fixture.settings.navigation.comparingModels)
    #expect(fixture.coordinator.preferences.value.speech == .qwen17)
}

@MainActor @Test func chooserShowsHowMuchOfAPausedDownloadIsSaved() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: 73_000_000, current: true)
    fixture.settings.navigation.page = .models
    let view = try await showTestWindow(fixture)
    let sheet = try await showChooser(fixture, in: view, from: "models.compare")
    let title = try #require(control("chooser.select.gigaam-dev", in: sheet))
    let detail: String? = title.accessibilityValue?()
    let saved = ByteCountFormatter.string(fromByteCount: 73_000_000, countStyle: .file)
    let total = ByteCountFormatter.string(fromByteCount: store.catalog.bytes(.gigaamDev), countStyle: .file)
    #expect(detail == "\(SpeechEngine.gigaamDev.purpose) · \(saved) of \(total) saved")
    let resume = try #require(control("chooser.download.gigaam-dev", in: sheet))
    #expect(resume.accessibilityLabel?() == "Resume GigaAM-Dev")
    #expect(resume.isAccessibilityEnabled?() == true)
    try capture(sheet, name: "SpeechModels-paused")
    try await pressTestButton("chooser.done", in: sheet)
}

@MainActor @Test(arguments: [false, true])
func tinyASRSelectionWorksInSetupAndSettingsWithoutStartingADownload(inSetup: Bool) async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    let navigation = fixture.settings.navigation
    navigation.page = inSetup ? .setup : .models
    if inSetup { navigation.move(to: .speech) }
    fixture.settings.window.appearance = NSAppearance(named: inSetup ? .aqua : .darkAqua)
    let view = try await showTestWindow(fixture)
    let picker = inSetup ? "setup.model" : "models.compare"
    let sheet = try await showChooser(fixture, in: view, from: picker)
    try await pressTestButton("chooser.select.tinyasr", in: sheet)
    #expect(!navigation.comparingModels)
    #expect(preferences.value.speech == .tinyASR)
    #expect(preferences.value.language == .automatic)
    #expect(!preferences.value.recommendsGigaAM)
    #expect(fixture.coordinator.library.transferring == nil)
    #expect(!fixture.coordinator.library.ready(.tinyASR))
    preferences.set(\.language, inSetup ? .keyboard : .ukrainian)
    await Task.yield()
    try capture(view, name: inSetup ? "TinyASR-setup" : "TinyASR-settings")
    #expect(control(inSetup ? "setup.language" : "speech.language", in: view) != nil)
    #expect(control("speech.selectGigaAM", in: view) == nil)
    if inSetup {
        let download = try #require(control("setup.download", in: view))
        let bytes = try ModelCatalog().bytes(.tinyASR)
        let size = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        #expect(download.accessibilityLabel?() == "Download \(size)")
        #expect(download.isAccessibilityEnabled?() == true)
    }
    #expect(preferences.saveProfile(named: "Compact"))
    let restored = try PreferenceStore(fixture.defaults).load()
    #expect(restored.speech == .tinyASR)
    #expect(restored.language == (inSetup ? .keyboard : .ukrainian))
    #expect(restored.activeProfile?.speech == .tinyASR)
    #expect(restored.activeProfile?.language == restored.language)
    navigation.inspect(.storage)
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    let button = try #require(control("storage.download.tinyasr", in: view))
    #expect(button.accessibilityLabel?() == "Download TinyASR")
    #expect(button.isAccessibilityEnabled?() == true)
}
