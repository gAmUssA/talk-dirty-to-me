import AppKit
import Carbon.HIToolbox
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func macKeyboardMetadataIdentifiesAllThreeLanguagesWithoutSwitchingLayouts() throws {
    let filter = [kTISPropertyInputSourceType as String: kTISTypeKeyboardLayout] as CFDictionary
    let available = try #require(TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource])
    var languages = Set<SpeechLanguage>()
    for source in available {
        if let language = KeyboardInput.language(of: source) { languages.insert(language) }
    }
    #expect(languages == [.english, .russian, .ukrainian])
    if let current = KeyboardInput.currentLanguage() {
        #expect(languages.contains(current))
    }
}

@MainActor @Test func menuSavesSupportedChoicesAndRejectsStaleLanguageActions() throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    let status = StatusMenu(coordinator: fixture.coordinator)
    defer { status.close() }
    let menu = status.menu
    let qwen = try #require(menu.item(withTitle: "Language · Automatic")?.submenu)
    #expect(qwen.items.map(\.title) == ["Automatic", "Follow Keyboard Layout", "English", "Russian"])
    qwen.performActionForItem(at: 1)
    #expect(try PreferenceStore(fixture.defaults).load().language == .keyboard)
    qwen.performActionForItem(at: 2)
    #expect(preferences.value.language == .keyboard)
    preferences.set(\.speech, .whisper)
    status.menuNeedsUpdate(menu)
    let whisper = try #require(menu.item(withTitle: "Language · Keyboard")?.submenu)
    #expect(whisper.item(withTitle: "Follow Keyboard Layout")?.state == .on)
    let ukrainian = whisper.indexOfItem(withTitle: "Ukrainian")
    try #require(ukrainian >= 0)
    whisper.performActionForItem(at: ukrainian)
    #expect(try PreferenceStore(fixture.defaults).load().language == .ukrainian)
    try #require(preferences.saveProfile(named: "Листи"))
    let profile = try #require(preferences.value.activeProfile)
    #expect(profile.summary.contains("Ukrainian"))
    preferences.set(\.language, .keyboard)
    preferences.set(\.speech, .gigaam)
    whisper.performActionForItem(at: 2)
    #expect(preferences.value.language == .keyboard)
    status.menuNeedsUpdate(menu)
    let giga = try #require(menu.item(withTitle: "Language · Keyboard")?.submenu)
    #expect(giga.item(withTitle: "Ukrainian") == nil)
    preferences.set(\.speech, .gigaamDev)
    status.menuNeedsUpdate(menu)
    #expect(!menu.items.contains { $0.title.hasPrefix("Language ·") })
    #expect(preferences.useProfile(profile))
    #expect(preferences.value.language == .ukrainian)
    #expect(fixture.coordinator.phase == .idle)
}

@MainActor @Test(arguments: [SpeechLanguage.english, .russian, .ukrainian])
func welcomeOffersTinyASROnlyForSingleLanguageExamples(language: SpeechLanguage) async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    let view = try await showTestWindow(fixture)
    let store = PreferenceStore(fixture.defaults)
    let initial = try store.load()
    #expect(control("setup.tinyasr", in: view) == nil)
    try await selectExample(language, in: view)
    #expect(try store.load() == initial)
    let button = try #require(control("setup.tinyasr", in: view))
    let label = try #require(button.accessibilityLabel?())
    #expect(label.contains(language.name) && label.contains("TinyASR"))
    try await pressTestButton("setup.tinyasr", in: view)
    var expected = initial
    expected.speech = .tinyASR
    expected.language = language
    #expect(try store.load() == expected)
    #expect(navigation.step == .speech)
    #expect(!fixture.coordinator.library.modifying)
    #expect(fixture.coordinator.library.installed.isEmpty)
    #expect(!fixture.coordinator.busy)
}

@MainActor @Test func ukrainianExampleOnlyChangesTheModelWhenConfirmed() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    let view = try await showTestWindow(fixture)
    let store = PreferenceStore(fixture.defaults)
    let initial = try store.load()
    try await selectExample(.ukrainian, in: view)
    try capture(view, name: "Ukrainian-example")
    #expect(try store.load() == initial)
    try await pressTestButton("setup.ukrainian", in: view)
    let saved = try store.load()
    #expect(navigation.step == .speech)
    #expect(saved.speech == .whisper)
    #expect(saved.language == .ukrainian)
    #expect(saved.style == initial.style)
    #expect(!saved.onboardingComplete)
    #expect(!fixture.coordinator.library.modifying)
    #expect(fixture.coordinator.library.installed.isEmpty)
    #expect(!fixture.coordinator.busy)
}

@MainActor private func selectExample(_ language: SpeechLanguage, in view: NSView) async throws {
    let element = try #require(control("setup.languageExample", in: view))
    let segments = try #require(element.accessibilityChildren?() as? [AnyObject])
    let index = try #require(segments.firstIndex { $0.accessibilityLabel?() == language.exampleLabel })
    let picker = try #require((element as? NSCell)?.controlView as? NSSegmentedControl)
    try #require(picker.segmentCount == 4 && index < picker.segmentCount)
    try #require(picker.isEnabled(forSegment: index))
    picker.selectedSegment = index
    try #require(picker.sendAction(picker.action, to: picker.target))
    await Task.yield()
    view.layoutSubtreeIfNeeded()
}

@MainActor @Test func keyboardIsVisibleInSetupAndSettingsInBothAppearances() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    let navigation = fixture.settings.navigation
    let view = try await showTestWindow(fixture)
    preferences.set(\.style, .clean)
    preferences.set(\.language, .keyboard)
    for engine in [SpeechEngine.whisper, .tinyASR, .gigaam, .qwen06] {
        preferences.set(\.speech, engine)
        navigation.openGuide()
        navigation.move(to: .speech)
        fixture.settings.window.appearance = NSAppearance(named: .aqua)
        await Task.yield()
        try capture(view, name: "Keyboard-\(engine.rawValue)-setup")
        let setup = engine == .gigaam ? "speech.gigaamLanguage" : "setup.language"
        #expect(control(setup, in: view) != nil)
        #expect((control("speech.selectGigaAM", in: view) != nil) == (engine == .qwen06))
        #expect(preferences.value.keyboardGuidance.contains("Ukrainian") == [.whisper, .tinyASR].contains(engine))
        navigation.inspect(.models)
        fixture.settings.window.appearance = NSAppearance(named: .darkAqua)
        await Task.yield()
        try capture(view, name: "Keyboard-\(engine.rawValue)-settings")
        let settings = engine == .gigaam ? "speech.gigaamLanguage" : "speech.language"
        #expect(control(settings, in: view) != nil)
        #expect(preferences.value.speechLanguageLabel == "Follow Keyboard Layout")
    }
    try #require(preferences.selectSpeech(.whisper, language: .ukrainian))
    #expect(try PreferenceStore(fixture.defaults).load().speech == .whisper)
    #expect(try PreferenceStore(fixture.defaults).load().language == .ukrainian)
    #expect(!fixture.coordinator.library.modifying)
    navigation.openGuide()
    navigation.move(to: .practice)
    await Task.yield()
    try capture(view, name: "Ukrainian-practice")
    #expect(preferences.value.language.example.contains("Перевір"))
    #expect(fixture.coordinator.phase == .idle)
}

@Test func ukrainianPreviewMatchesTheSelectedStyle() {
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = .ukrainian
    #expect(settings.speech.purpose.contains("Ukrainian"))
    func example() -> StyleExample { StyleExample(settings, appleReady: true, qwenReady: true) }
    let natural = example()
    #expect(natural.input == "ну надішли зміни команді")
    #expect(natural.preview == "Ну, надішли зміни команді.")
    settings.style = .verbatim
    #expect(example().preview == natural.input)
    settings.style = .clean
    #expect(example().preview == natural.preview)
    #expect(example().explanation.contains("Natural"))
    settings.text = .none
    #expect(example().preview == natural.input)
    #expect(example().explanation.contains("original transcription"))
}

@Test func ukrainianCleanKeepsWordsAndAppliesTheSavedVocabulary() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let provider = LocalEngines(store: ModelStore(root: root, catalog: try ModelCatalog()))
    let processor = TranscriptProcessor(provider: provider)
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = .ukrainian
    settings.vocabulary = try Vocabulary([.init("GitHub", heardAs: "гітхаб")])
    let original = "ну перевір оновлення в гітхаб"
    let natural = try await processor.process(original, settings: settings)
    #expect(natural.beforeVocabulary == "Ну, перевір оновлення в гітхаб.")
    #expect(natural.text == "Ну, перевір оновлення в GitHub.")
    settings.style = .clean
    for engine in [TextEngine.automatic, .apple, .qwen] {
        settings.text = engine
        #expect(TranscriptRules.candidates(for: settings).isEmpty)
        let result = try await processor.process(original, settings: settings)
        #expect(result.outcome == .unchanged)
        #expect(result.processor == .none)
        #expect(result.beforeVocabulary == natural.beforeVocabulary)
        #expect(result.text == natural.text)
    }
    settings.text = .none
    #expect(try await processor.process(original, settings: settings) == Transcript(original))
    settings.style = .verbatim
    #expect(try await processor.process(original, settings: settings) == Transcript(original))
}
