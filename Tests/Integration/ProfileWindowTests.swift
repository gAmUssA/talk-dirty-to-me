import AppKit
import DictationKit
import Testing

@MainActor @Test func bilingualRouteSelectsBothChoicesWithoutStartingATransfer() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    preferences.set(\.speech, .whisper)
    preferences.set(\.language, .russian)
    preferences.set(\.style, .verbatim)
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    let view = try await showTestWindow(fixture)
    let initial = try PreferenceStore(fixture.defaults).load()
    #expect(initial.speech == .whisper)
    #expect(initial.language == .russian)
    try await pressTestButton("setup.bilingual", in: view)
    let result = try PreferenceStore(fixture.defaults).load()
    #expect(navigation.step == .speech)
    #expect(result.speech == .gigaam)
    #expect(result.language == .automatic)
    #expect(result.style == .verbatim)
    #expect(!result.onboardingComplete)
    #expect(!fixture.coordinator.library.modifying)
    #expect(fixture.coordinator.library.installed.isEmpty)
    #expect(!fixture.coordinator.busy)
}

@MainActor @Test func concurrentInventoryChecksWaitForTheLatestResult() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        library.close()
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let checks = (0..<4).map { _ in
        Task { @MainActor in
            await library.refreshLocal()
            return library.readiness(.gigaam)
        }
    }
    for check in checks {
        #expect(await check.value == "Download required")
    }
    #expect(library.connected)
    #expect(!library.checking)
}

@MainActor @Test func absentProfileModelKeepsPreferencesAndNeverInstallsAnything() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let settings = coordinator.preferences
    #expect(settings.selectBilingualSpeech())
    #expect(settings.saveProfile(named: "Bilingual"))
    let entry = try #require(settings.value.activeProfile)
    settings.set(\.speech, .whisper)
    settings.set(\.language, .english)
    settings.set(\.style, .verbatim)
    #expect(settings.saveProfile(named: "Terminal"))
    let initial = settings.value
    let result = await coordinator.selectProfile(entry)
    #expect(result == .needsModel)
    #expect(try PreferenceStore(fixture.defaults).load() == initial)
    #expect(settings.value.activeProfile?.name == "Terminal")
    #expect(settings.issue?.contains("Download required") == true)
    #expect(!coordinator.library.modifying)
    #expect(coordinator.library.installed.isEmpty)
    let store = try #require(coordinator.library.manager?.store)
    #expect(try FileManager.default.contentsOfDirectory(atPath: store.root.path).isEmpty)
    settings.removeProfile(entry)
    #expect(await coordinator.selectProfile(entry) == .unavailable)
    #expect(!settings.useProfile(entry))
    #expect(settings.value.speech == .whisper)
    #expect(settings.value.profiles?.entries.count == 1)
    let last = try #require(settings.value.activeProfile)
    settings.removeProfile(last)
    #expect(settings.value.profiles == nil)
    #expect(settings.value.style == .verbatim)
    #expect(try PreferenceStore(fixture.defaults).load() == settings.value)
}

@MainActor @Test func profileChoiceRechecksTheFolderEvenWhenTheInventoryWasReady() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let settings = coordinator.preferences
    let library = coordinator.library
    let store = try #require(library.manager?.store)
    let model = store.directory(.gigaam)
    try FileManager.default.createDirectory(at: model, withIntermediateDirectories: false)
    let file = model.appending(path: "gigaam-multilingual-v2-e2e-rnnt-Q8_0.gguf")
    // The inventory checks sizes. This sparse file is never decoded or passed to a running engine.
    try Data().write(to: file)
    let sparse = try FileHandle(forWritingTo: file)
    try sparse.truncate(atOffset: 827_548_800)
    try sparse.close()
    try #require(settings.selectBilingualSpeech())
    try #require(settings.saveProfile(named: "Mixed"))
    let entry = try #require(settings.value.activeProfile)
    settings.set(\.speech, .whisper)
    settings.set(\.language, .english)
    settings.set(\.style, .verbatim)
    let selected = await coordinator.selectProfile(entry)
    #expect(selected == .selected)
    #expect(settings.value.activeProfile?.name == "Mixed")
    #expect(settings.value.speech == .gigaam)
    #expect(settings.value.language == .automatic)
    #expect(settings.value.style == .natural)
    settings.set(\.speech, .qwen06)
    try FileManager.default.removeItem(at: store.root)
    #expect(library.ready(.gigaam))
    let missing = await coordinator.selectProfile(entry)
    #expect(missing == .needsModel)
    #expect(settings.value.speech == .qwen06)
    #expect(settings.issue?.contains("Drive disconnected") == true)
    #expect(!library.modifying)
}

@MainActor @Test(.timeLimit(.minutes(1))) func selectingAMissingModelOpensStorageFromTheMenu() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let settings = coordinator.preferences
    try #require(settings.saveProfile(named: "Chat"))
    settings.set(\.speech, .gigaam)
    let initial = settings.value
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let picker = try #require(status.menu.item(withTitle: "Profiles")?.submenu)
    let chat = picker.indexOfItem(withTitle: "Chat")
    try #require(chat >= 0)
    let (pages, response) = AsyncStream.makeStream(of: SettingsPage.self)
    status.openSettings = {
        response.yield($0)
        response.finish()
    }
    picker.performActionForItem(at: chat)
    var iterator = pages.makeAsyncIterator()
    #expect(await iterator.next() == .storage)
    #expect(settings.value == initial)
    #expect(!coordinator.library.modifying)
}

@MainActor @Test func profileSettingsAndWaveformMenuStayInSync() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let preferences = coordinator.preferences
    let navigation = fixture.settings.navigation
    navigation.page = .profiles
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let view = try await showTestWindow(fixture)
    let field = try #require(editableTextFields(view).first)
    try #require(fixture.settings.window.makeFirstResponder(field))
    let editor = try #require(field.currentEditor() as? NSTextView)
    editor.insertText("Chat", replacementRange: editor.selectedRange())
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    try await pressTestButton("profiles.save", in: view)
    #expect(preferences.value.activeProfile?.name == "Chat")
    preferences.set(\.style, .verbatim)
    try #require(preferences.saveProfile(named: "Rex"))
    await Task.yield()
    try capture(view, name: "Profiles-Saved")
    status.menuNeedsUpdate(status.menu)
    let picker = try #require(status.menu.item(withTitle: "Profile · Rex")?.submenu)
    #expect(picker.item(withTitle: "Chat")?.state == .off)
    #expect(picker.item(withTitle: "Rex")?.state == .on)
    #expect(picker.item(withTitle: "Rex")?.subtitle == "Qwen3-ASR 1.7B · Download required")
    var opened: SettingsPage?
    status.openSettings = { opened = $0 }
    let manage = picker.indexOfItem(withTitle: "Manage Profiles…")
    try #require(manage >= 0)
    picker.performActionForItem(at: manage)
    #expect(opened == .profiles)
    preferences.set(\.style, .clean)
    status.menuNeedsUpdate(status.menu)
    #expect(status.menu.item(withTitle: "Profiles")?.submenu != nil)
    try await pressTestButton("profiles.storage", in: view)
    #expect(navigation.page == .storage)
}
