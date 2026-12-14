import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor
func capture(_ view: NSView, name: String) throws {
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    #expect(view.bounds.width > 0)
    #expect(view.bounds.height > 0)
    let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
    view.cacheDisplay(in: view.bounds, to: bitmap)
    let data = try #require(bitmap.representation(using: .png, properties: [:]))
    #expect(!data.isEmpty)
    Attachment.record(Array(data), named: name + ".png")
}

@MainActor @Test func settingsPagesFitBothAppearances() async throws {
    _ = NSApplication.shared
    let domain = "dictation-window-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let preferences = PreferencesController(store: PreferenceStore(defaults))
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await library.refreshLocal()
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    let settings = SettingsWindow(coordinator: coordinator)
    defer { settings.window.close() }
    #expect(settings.window.title == "Talk Dirty to Me")
    #expect(settings.window.contentMinSize.width >= 725)
    for scheme in [ColorScheme.light, .dark] {
        settings.window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        for page in SettingsPage.allCases {
            let navigation = SettingsNavigation()
            navigation.page = page
            let view = SettingsView(coordinator: coordinator, navigation: navigation).environment(
                \.colorScheme, scheme)
            let host = NSHostingView(rootView: view)
            settings.window.contentView = host
            settings.window.setContentSize(NSSize(width: 790, height: 610))
            settings.window.orderFront(nil)
            settings.window.displayIfNeeded()
            try capture(host, name: page.rawValue + (scheme == .dark ? "-dark" : "-light"))
            #expect(host.bounds.width == 790)
            #expect(host.bounds.height == 610)
        }
    }
    try coordinator.close()
}

@MainActor @Test func statusMenuReflectsEffectiveSettings() throws {
    _ = NSApplication.shared
    let domain = "dictation-menu-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let preferences = PreferencesController(store: PreferenceStore(defaults))
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let unrelated = NSMenu()
    unrelated.addItem(withTitle: "Other", action: nil, keyEquivalent: "")
    status.menuNeedsUpdate(unrelated)
    #expect(unrelated.items.first?.title == "Other")
    let menu = status.menu
    #expect(menu.items.first?.title == "Start Dictation")
    let check = try #require(menu.item(withTitle: "Check Editor"))
    #expect(check.isEnabled)
    #expect(check.action != nil)
    #expect(check.toolTip == "Check the cursor and permissions without recording or typing.")
    #expect(menu.item(withTitle: "Natural")?.state == .on)
    #expect(menu.item(withTitle: "Settings…")?.keyEquivalent == ",")
    let index = menu.indexOfItem(withTitle: "Clean")
    try #require(index >= 0)
    menu.performActionForItem(at: index)
    #expect(preferences.value.style == .clean)
    preferences.set(\.holdToTalk, true)
    status.menuNeedsUpdate(menu)
    #expect(menu.item(withTitle: "Clean")?.state == .on)
    #expect(menu.item(withTitle: "Hold ⌥ Space") != nil)
    try coordinator.close()
}
