import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor
struct GuideFixture {
    let domain: String
    let defaults: UserDefaults
    let root: URL
    let coordinator: DictationCoordinator
    let settings: SettingsWindow

    init(
        checkInsertion: @escaping () -> Bool = { TextInsertionService.authorized },
        output: DictationOutput = DictationOutput(), historyFixture: HistoryFixture? = nil
    ) throws {
        _ = NSApplication.shared
        domain = "setup-window-tests-\(UUID().uuidString)"
        let userDefaults = UserDefaults(suiteName: domain)
        defaults = try #require(userDefaults)
        root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        coordinator = DictationCoordinator(
            preferences: PreferencesController(store: PreferenceStore(defaults), checkInsertion: checkInsertion),
            library: ModelLibrary(location: ModelLocation(base: root)), output: output,
            insertion: TextInsertionService(pasteboard: historyFixture?.board ?? .general),
            history: historyFixture?.history ?? DictationHistory())
        settings = SettingsWindow(coordinator: coordinator)
    }

    func close() {
        settings.window.close()
        defaults.removePersistentDomain(forName: domain)
        do { try coordinator.close() } catch { Issue.record(error) }
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
}

@MainActor @Test func reopeningRestoresOneWindowAndKeepsGuideNavigation() throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let settings = fixture.settings
    let window = settings.window
    let navigation = settings.navigation
    #expect(!window.isVisible)
    #expect(!window.isReleasedWhenClosed)
    settings.reopen()
    #expect(window.isVisible)
    #expect(navigation.page == .overview)
    navigation.openGuide()
    navigation.move(to: .speech)
    navigation.inspect(.storage)
    window.performClose(nil)
    #expect(!window.isVisible)
    settings.reopen()
    settings.reopen()
    #expect(window.isVisible)
    #expect(settings.window === window)
    #expect(navigation.page == .storage)
    #expect(navigation.returnToGuide)
    #expect(navigation.step == .speech)
    #expect(!fixture.coordinator.preferences.value.onboardingComplete)
    #expect(fixture.coordinator.phase == .idle)
}

@MainActor
func control(_ id: String, in element: AnyObject) -> AnyObject? {
    if element.accessibilityIdentifier?() == id { return element }
    for child in element.accessibilityChildren?() ?? [] {
        if let match = control(id, in: child as AnyObject) { return match }
    }
    return nil
}

@MainActor @Test func accessButtonShowsRecoveryForThisCopyAndRechecksPermission() async throws {
    NSApplication.shared.finishLaunching()
    var trusted = false
    let fixture = try GuideFixture(checkInsertion: { trusted })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let settings = fixture.settings
    let window = settings.window
    window.setContentSize(window.contentMinSize)
    let panel = RecordingPanel(coordinator: coordinator) {
        settings.navigation.page = .privacy
        window.orderFront(nil)
    }
    defer { panel.show(.hidden) }
    coordinator.feedback.changed = { [weak panel] in panel?.show($0) }
    coordinator.feedback.present(.accessRequired(copy: true))
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)
    await Task.yield()
    let host = try #require(panel.contentView)
    try capture(host, name: "TypingAccessPanel")
    let access = try #require(control("recording.access", in: host))
    #expect(access.accessibilityPerformPress?() == true)
    #expect(settings.navigation.page == .privacy)
    #expect(window.isVisible)
    let contents = try #require(window.contentView)
    await Task.yield()
    try capture(contents, name: "TypingRecovery")
    let reveal = try #require(control("typing.reveal", in: contents))
    #expect(reveal.accessibilityLabel?() == "Show App in Finder")
    let refresh = try #require(control("typing.refresh", in: contents))
    #expect(refresh.accessibilityPerformPress?() == true)
    await Task.yield()
    try capture(contents, name: "TypingDenied")
    #expect(!coordinator.preferences.allowsInsertion)
    #expect(control("typing.denied", in: contents) != nil)
    #expect(coordinator.feedback.display == .accessRequired(copy: true))
    trusted = true
    let again = try #require(control("typing.refresh", in: contents))
    #expect(again.accessibilityPerformPress?() == true)
    #expect(coordinator.preferences.allowsInsertion)
    #expect(
        coordinator.feedback.display
            == .copy("Typing access is on. Copy this result. Start a new dictation at your cursor."))
    try capture(host, name: "TypingGranted")
    #expect(control("recording.access", in: host) == nil)
    #expect(coordinator.phase == .idle)
}

@MainActor @Test func firstRunOffersGigaAMBeforeAnyModelIsInstalled() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let preferences = coordinator.preferences
    let navigation = fixture.settings.navigation
    let window = fixture.settings.window
    let view = try #require(window.contentView)
    navigation.openGuide()
    navigation.move(to: .speech)
    window.setContentSize(window.contentMinSize)
    window.orderFront(nil)
    // A local query asks SwiftUI to expose the hosting view’s accessibility tree.
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)
    await Task.yield()
    await coordinator.library.refreshLocal()
    try #require(coordinator.library.connected)
    try capture(view, name: "GigaAM-recommendation")
    #expect(coordinator.library.installed.isEmpty)
    #expect(preferences.value.speech == .qwen17)
    let select = try #require(control("speech.selectGigaAM", in: view))
    #expect(select.isAccessibilityEnabled?() == true)
    #expect(select.accessibilityPerformPress?() == true)
    await Task.yield()
    try capture(view, name: "GigaAM-download")
    #expect(preferences.value.speech == .gigaam)
    #expect(preferences.value.language == .automatic)
    #expect(coordinator.library.readiness(.gigaam) == "Download required")
    #expect(!coordinator.library.modifying)
    let download = try #require(control("setup.download", in: view))
    #expect(download.isAccessibilityEnabled?() == true)
    let size = ByteCountFormatter.string(fromByteCount: 827_548_800, countStyle: .file)
    #expect(download.accessibilityLabel?() == "Download \(size)")
    #expect(SpeechRequest(preferences.value).decoding == .continuous)
    #expect(preferences.value.splitAtPauses)
    preferences.set(\.language, .english)
    let restored = try PreferenceStore(fixture.defaults).load()
    #expect(restored.speech == .gigaam)
    #expect(restored.language == .english)
    #expect(!restored.onboardingComplete)
    #expect(coordinator.phase == .idle)
    window.appearance = NSAppearance(named: .darkAqua)
    try capture(view, name: "GigaAM-hint")
    try await verifyGigaAMSettings(fixture, in: view)
}

@MainActor
private func verifyGigaAMSettings(_ fixture: GuideFixture, in view: NSView) async throws {
    let preferences = fixture.coordinator.preferences
    fixture.settings.navigation.inspect(.models)
    try capture(view, name: "GigaAM-settings")
    preferences.set(\.speech, .whisper)
    #expect(preferences.value.language == .english)
    preferences.set(\.language, .automatic)
    #expect(SpeechRequest(preferences.value).decoding == .phrases)
    view.layoutSubtreeIfNeeded()
    let select = try #require(control("speech.selectGigaAM", in: view))
    #expect(select.accessibilityPerformPress?() == true)
    #expect(preferences.value.speech == .gigaam)
    fixture.settings.navigation.inspect(.storage)
    await Task.yield()
    try capture(view, name: "GigaAM-storage")
    let download = try #require(control("storage.download.gigaam", in: view))
    #expect(download.accessibilityLabel?() == "Download GigaAM Multilingual v2")
    #expect(download.isAccessibilityEnabled?() == true)
    #expect(!fixture.coordinator.library.modifying)
}

@MainActor @Test func setupGuideFitsEveryStepInLightAndDark() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    await Task.yield()
    await coordinator.library.refreshLocal()
    try #require(coordinator.library.connected)
    let window = fixture.settings.window
    // AppKit may fit a newly presented window to a narrow display before applying the test size.
    window.orderFront(nil)
    for scheme in [ColorScheme.light, .dark] {
        let dark = scheme == .dark
        let size = dark ? NSSize(width: 790, height: 610) : window.contentMinSize
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        coordinator.preferences.set(\.style, dark ? .clean : .natural)
        coordinator.preferences.set(\.holdToTalk, dark)
        for step in SetupStep.allCases {
            let navigation = SettingsNavigation()
            navigation.openGuide()
            navigation.move(to: step)
            let view = SettingsView(coordinator: coordinator, navigation: navigation)
                .environment(\.colorScheme, scheme)
            let host = NSHostingView(rootView: view)
            window.contentView = host
            window.setContentSize(size)
            window.displayIfNeeded()
            try capture(host, name: "Step-\(step.name)-" + (dark ? "dark" : "light"))
            #expect(host.bounds.size == size)
            #expect(host.fittingSize.width <= size.width)
            #expect(host.fittingSize.height <= size.height)
            #expect(coordinator.phase == .idle)
        }
    }
    #expect(!coordinator.preferences.value.onboardingComplete)
    #expect(!coordinator.library.modifying)
}

@MainActor @Test func guideReservesShortcutsAndReopensFromTheMenu() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    await coordinator.library.refreshLocal()
    let navigation = fixture.settings.navigation
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    status.openSettings = { page in
        if page == .setup { navigation.openGuide() }
    }
    let index = status.menu.indexOfItem(withTitle: "Setup Guide…")
    try #require(index >= 0)
    status.menu.performActionForItem(at: index)
    #expect(navigation.page == .setup)
    #expect(coordinator.practiceRequirement == .speech)
    coordinator.focusedSetup = { navigation.page == .setup ? navigation.step : nil }
    for step in SetupStep.allCases {
        navigation.move(to: step)
        coordinator.handle(.begin)
        coordinator.handle(.toggle)
        coordinator.togglePractice()
        #expect(!coordinator.busy)
        #expect(coordinator.feedback.display == .hidden)
        #expect(!coordinator.output.practicing)
    }
    var cancellations = 0
    navigation.leavePractice = { cancellations += 1 }
    navigation.move(to: .access)
    #expect(cancellations == 1)
    navigation.move(to: .practice)
    navigation.inspect(.models)
    #expect(cancellations == 2)
    coordinator.togglePractice()
    #expect(coordinator.feedback.display == .hidden)
    coordinator.handle(.begin)
    #expect(coordinator.feedback.display != .hidden)
    navigation.openGuide()
    fixture.settings.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification))
    #expect(cancellations == 3)
    fixture.settings.windowWillClose(Notification(name: NSWindow.willCloseNotification))
    #expect(cancellations == 4)
    #expect(!coordinator.preferences.value.onboardingComplete)
}

@MainActor @Test func keyboardMovesBetweenGuideStepsWithoutStartingDictation() throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let window = fixture.settings.window
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    window.orderFront(nil)
    window.contentView?.layoutSubtreeIfNeeded()
    window.displayIfNeeded()
    func send(_ character: String, code: UInt16, flags: NSEvent.ModifierFlags) throws {
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                windowNumber: window.windowNumber, context: nil, characters: character,
                charactersIgnoringModifiers: character, isARepeat: false, keyCode: code))
        let handled = window.performKeyEquivalent(with: event)
        #expect(handled)
        window.contentView?.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
    }
    try send("\r", code: 36, flags: [])
    #expect(navigation.step == .speech)
    try send("\u{F702}", code: 123, flags: [.command, .function, .numericPad])
    #expect(navigation.step == .welcome)
    window.close()
    #expect(!fixture.coordinator.preferences.value.onboardingComplete)
    #expect(!fixture.coordinator.busy)
}

@MainActor @Test func controlsRecognizeOnlyTheRegisteredShortcutAndNeverStartAudio() throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    coordinator.focusedSetup = { .controls }
    coordinator.handle(.toggle)
    #expect(coordinator.rehearsal == .waiting)
    coordinator.receivedShortcut(.finish)
    #expect(coordinator.rehearsal == .waiting)
    coordinator.receivedShortcut(.begin)
    #expect(coordinator.rehearsal == .holding)
    coordinator.receivedShortcut(.finish)
    #expect(coordinator.rehearsal == .verified)
    coordinator.leavePractice()
    #expect(coordinator.rehearsal == .waiting)
    coordinator.receivedShortcut(.toggle)
    #expect(coordinator.rehearsal == .pressAgain)
    coordinator.receivedShortcut(.toggle)
    #expect(coordinator.rehearsal == .verified)
    coordinator.receivedShortcut(.cancel)
    #expect(coordinator.rehearsal == .waiting)
    coordinator.rehearsal = .unavailable
    coordinator.leavePractice()
    coordinator.receivedShortcut(.begin)
    #expect(coordinator.rehearsal == .unavailable)
    coordinator.focusedSetup = { .welcome }
    coordinator.rehearsal = .waiting
    coordinator.receivedShortcut(.begin)
    #expect(coordinator.rehearsal == .waiting)
    #expect(coordinator.phase == .idle)
    #expect(coordinator.feedback.display == .hidden)
    #expect(!coordinator.canCopy)
    coordinator.focusedSetup = nil
    coordinator.receivedShortcut(.begin)
    #expect(coordinator.feedback.display != .hidden)
}

@MainActor @Test func firstExternalScanWaitsForAnExplicitAction() async throws {
    let domain = "setup-volume-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer {
        defaults.removePersistentDomain(forName: domain)
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let drive = "offline-\(UUID().uuidString)"
    let record: [String: Any] = [
        "version": 1, "schema_version": 2, "path": "/Volumes/\(drive)/Models"
    ]
    try JSONSerialization.data(withJSONObject: record).write(to: root.appending(path: "storage.json"))
    let location = ModelLocation(base: root)
    let library = ModelLibrary(location: location)
    let preferences = PreferencesController(store: PreferenceStore(defaults))
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    #expect(library.pendingDrive == drive)
    let volume = URL(fileURLWithPath: "/Volumes/\(drive)", isDirectory: true)
    #expect(!library.tracksVolume(volume))
    #expect(!library.checking)
    #expect(library.storage == nil)
    #expect(library.storageLocation == "on \(drive)")
    #expect(library.folderStatus.contains("Check drive"))
    await library.refreshLocal()
    #expect(library.pendingDrive == drive)
    #expect(!library.ready(.whisper))
    #expect(library.readiness(.whisper).contains("Check drive"))
    #expect(library.readiness(.gigaam).contains("Check drive"))
    #expect(!library.readiness(.appleEnglish).contains("Check drive"))
    coordinator.handle(.begin)
    #expect(coordinator.phase == .idle)
    #expect(coordinator.feedback.display != .hidden)
    await library.refreshLocal(checkDrive: true)
    #expect(library.pendingDrive == nil)
    #expect(library.tracksVolume(volume))
    #expect(!library.tracksVolume(URL(fileURLWithPath: "/Volumes/offline", isDirectory: true)))
    #expect(!library.tracksVolume(URL(fileURLWithPath: "/", isDirectory: true)))
    #expect(!library.connected)
    #expect(library.readiness(.whisper) == "Drive disconnected")
    #expect(library.storage == nil)
    #expect(library.folderStatus == "Folder unavailable")
    #expect(library.readiness(.gigaam) == "Drive disconnected")
    try coordinator.close()
    preferences.set(\.onboardingComplete, true)
    let next = DictationCoordinator(preferences: preferences, library: ModelLibrary(location: location))
    #expect(next.library.pendingDrive == nil)
    #expect(next.library.checking)
    try next.close()
}
