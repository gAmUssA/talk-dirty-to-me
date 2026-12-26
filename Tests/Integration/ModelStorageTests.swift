import AppKit
import CryptoKit
import DictationKit
import SwiftUI
import Testing

func stagingLocation(_ store: ModelStore) throws -> String {
    let volume = try #require(store.root.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString)
    let attributes = try FileManager.default.attributesOfItem(atPath: store.root.path)
    let inode = try #require(attributes[.systemFileNumber] as? NSNumber)
    return SHA256.hash(data: Data("\(volume)/\(inode)".utf8)).map { String(format: "%02x", $0) }.joined()
}

func stagedDev(in store: ModelStore, bytes: Int, current: Bool) throws -> URL {
    let location = try stagingLocation(store)
    let revision =
        current
        ? "c29407f70a841ed42d37e2dd7a562b3d757e6ebc1a78644890873ca1816cd25b"
        : String(repeating: "0", count: 64)
    let stage = store.root.appending(path: ".tdtm-partial-schema_version-1-gigaam-dev-\(location)-\(revision)")
    try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: false)
    let file = stage.appending(path: "GigaAM-Dev-Q8_0.gguf")
    try Data().write(to: file)
    let handle = try FileHandle(forWritingTo: file)
    try handle.truncate(atOffset: UInt64(bytes))
    try handle.close()
    return file
}

@MainActor @Test func storageClassifiesEachSavedFileOnce() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    #expect(library.storage == nil)
    await library.refreshLocal()
    #expect(library.storage?.total == 0)
    _ = try stagedDev(in: store, bytes: 209_000_000, current: true)
    _ = try stagedDev(in: store, bytes: 81_000_000, current: false)
    await library.refreshLocal()
    let usage = try #require(library.storage)
    #expect(usage[.paused] == 209_000_000)
    #expect(usage[.unused] == 81_000_000)
    #expect(usage.unused.count == 1)
    #expect(usage.total == 290_000_000)
    let catalog = store.catalog
    let downloads = library.downloads
    let active = ModelStorage(catalog: catalog, installed: [], downloads: downloads, active: .gigaamDev)
    #expect(active.total == 81_000_000)
    #expect(active[.paused] == 0)
    let installed = ModelStorage(
        catalog: catalog, installed: [.gigaamDev, .cleanup], downloads: downloads, active: nil)
    #expect(installed[.speech] == catalog.bytes(.gigaamDev))
    #expect(installed[.cleanup] == catalog.bytes(.cleanup))
    #expect(installed[.unused] == 290_000_000)
    #expect(installed[.paused] == 0)
    #expect(installed.unused == downloads)
    #expect(installed.total == catalog.bytes(.gigaamDev) + catalog.bytes(.cleanup) + usage.total)
}

@MainActor @Test func folderAccessKeepsRecognizedUnusedDownloadsAvailableWithoutReportingTotals() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: 81_000_000, current: false)
    let restricted = store.directory(.whisper)
    let manager = FileManager.default
    try manager.createDirectory(at: restricted, withIntermediateDirectories: false)
    try manager.setAttributes([.posixPermissions: 0o000], ofItemAtPath: restricted.path)
    defer {
        do {
            try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: restricted.path)
        } catch { Issue.record(error) }
    }
    fixture.settings.navigation.page = .storage
    let view = try await showTestWindow(fixture)
    try #require(library.needsAccess)
    #expect(library.storage?.unused == library.downloads)
    #expect(library.folderStatus == "Folder access required")
    #expect(control("storage.total", in: view) == nil)
    #expect(control("storage.unavailable", in: view) != nil)
    let unused = try #require(control("storage.discard.gigaam-dev", in: view))
    #expect(unused.isAccessibilityEnabled?() == true)
    #expect(library.downloads.count == 1)
}

@MainActor @Test func storageFollowsTheSelectedVolumeWhileTheWindowStaysOpen() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let center = NotificationCenter()
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: 46_000_000, current: true)
    let navigation = fixture.settings.navigation
    navigation.page = .storage
    let content = SettingsView(coordinator: fixture.coordinator, navigation: navigation, volumeEvents: center)
    fixture.settings.window.contentViewController = NSHostingController(rootView: content)
    let view = try await showTestWindow(fixture)
    try #require(library.storage?.total == 46_000_000)
    let offline = fixture.root.appending(path: "Offline")
    try FileManager.default.moveItem(at: store.root, to: offline)
    try await notifyVolume(center, fixture.root, library: library, connected: false)
    #expect(library.storage == nil)
    view.layoutSubtreeIfNeeded()
    #expect(control("storage.unavailable", in: view) != nil)
    #expect(control("storage.total", in: view) == nil)
    try FileManager.default.moveItem(at: offline, to: store.root)
    try await notifyVolume(center, fixture.root, library: library, connected: true)
    #expect(library.storage?.total == 46_000_000)
    #expect(library.readiness(.gigaamDev) == "Download paused")
    #expect(library.recentInstall == nil)
}

@MainActor private func notifyVolume(
    _ center: NotificationCenter, _ volume: URL, library: ModelLibrary, connected: Bool
) async throws {
    center.post(
        name: connected ? NSWorkspace.didMountNotification : NSWorkspace.didUnmountNotification,
        object: nil, userInfo: [NSWorkspace.volumeURLUserInfoKey: volume])
    let deadline = ContinuousClock.now + .seconds(3)
    while library.connected != connected && ContinuousClock.now < deadline { await Task.yield() }
    try #require(library.connected == connected)
    await Task.yield()
}

@MainActor @Test func completeStagedDownloadOffersLocalVerificationAndRejectsBadBytes() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let library = coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: Int(store.catalog.bytes(.gigaamDev)), current: true)
    fixture.settings.navigation.page = .storage
    let view = try await showTestWindow(fixture)
    #expect(library.readiness(.gigaamDev) == "Ready to verify")
    let verify = try #require(control("storage.resume.gigaam-dev", in: view))
    #expect(verify.accessibilityLabel?() == "Verify GigaAM-Dev")
    try capture(view, name: "Storage-verify")
    let original = coordinator.preferences.value
    try await pressTestButton("storage.resume.gigaam-dev", in: view)
    await library.waitForUnload()
    #expect(library.issue == StorageError.corruptDownload("GigaAM-Dev-Q8_0.gguf").localizedDescription)
    #expect(library.download == nil)
    #expect(library.recentInstall == nil)
    #expect(!library.installed.contains(.gigaamDev))
    #expect(library.storage?.total == 0)
    #expect(coordinator.preferences.value == original)
}

@MainActor @Test func storageShowsTheFolderBreakdownInBothAppearances() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let library = fixture.coordinator.library
    let store = try #require(library.manager?.store)
    _ = try stagedDev(in: store, bytes: 120_000_000, current: true)
    _ = try stagedDev(in: store, bytes: 73_000_000, current: false)
    let storage = ModelStorage(
        catalog: store.catalog, installed: [.cleanup, .gigaam, .whisper, .parakeet],
        downloads: try store.partialDownloads(), active: nil)
    let window = fixture.settings.window
    for dark in [false, true] {
        let content = StorageBreakdown(
            storage: storage, location: "on External SSD", incomplete: false, downloading: false
        )
        .padding(20)
        .frame(width: 475)
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, dark ? .dark : .light)
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let host = NSHostingView(rootView: content)
        window.contentView = host
        window.orderFront(nil)
        let size = host.fittingSize
        #expect(size.width == 475)
        host.setFrameSize(size)
        try capture(host, name: dark ? "Storage-breakdown-dark" : "Storage-breakdown-light")
        #expect(control("storage.total", in: host) != nil)
        for category in ModelStorage.Category.allCases {
            #expect(control("storage.bytes.\(category.rawValue)", in: host) != nil)
        }
    }
}
