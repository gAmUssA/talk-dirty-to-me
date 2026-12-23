import AppKit
import CryptoKit
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func aChannelButtonPersistsOnlyTheChosenInputWithoutOpeningTheMicrophone() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let preferences = fixture.coordinator.preferences
    let channels = InputChannels(preferences: preferences, deviceID: "studio", levels: [0, 0.25, 0.91])
    let content = channels.padding(12).frame(width: 350).background(Color(nsColor: .windowBackgroundColor))
    let view = NSHostingView(rootView: content)
    let window = fixture.settings.window
    window.contentView = view
    window.orderFront(nil)
    await Task.yield()
    try capture(view, name: "input-channels")
    let second = try #require(control("input.channel.2", in: view))
    #expect(second.accessibilityLabel?() == "Channel 2")
    try await pressTestButton("input.channel.2", in: view)
    let saved = try PreferenceStore(fixture.defaults).load()
    #expect(saved.channel(for: "studio") == 2)
    #expect(saved.channel(for: "other") == 1)
    #expect(!preferences.inputCheck.running)
    try capture(view, name: "input-channel-selected")
    try await pressTestButton("input.channel.1", in: view)
    #expect(try PreferenceStore(fixture.defaults).load().channel(for: "studio") == 1)
}

@MainActor @Test func setupAndStorageFindTheSamePausedDownloadAfterLaunch() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let library = coordinator.library
    let store = try #require(library.manager?.store)
    let volume = try #require(store.root.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString)
    let attributes = try FileManager.default.attributesOfItem(atPath: store.root.path)
    let inode = try #require(attributes[.systemFileNumber] as? NSNumber)
    let location = SHA256.hash(data: Data("\(volume)/\(inode)".utf8)).map { String(format: "%02x", $0) }.joined()
    let revision = "c29407f70a841ed42d37e2dd7a562b3d757e6ebc1a78644890873ca1816cd25b"
    let stage = store.root.appending(path: ".tdtm-partial-schema_version-1-gigaam-dev-\(location)-\(revision)")
    try FileManager.default.createDirectory(at: stage, withIntermediateDirectories: false)
    try Data(repeating: 0x61, count: 1_048_576).write(to: stage.appending(path: "GigaAM-Dev-Q8_0.gguf"))
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    navigation.move(to: .speech)
    coordinator.preferences.set(\.speech, .gigaamDev)
    let view = try await showTestWindow(fixture)
    let partial = try #require(library.paused(.gigaamDev))
    #expect(partial.bytes == 1_048_576)
    #expect(!library.ready(.gigaamDev))
    #expect(library.readiness(.gigaamDev) == "Download paused")
    let remaining = ByteCountFormatter.string(fromByteCount: 254_027_776, countStyle: .file)
    try capture(view, name: "setup-resume")
    let setup = try #require(control("setup.download", in: view))
    #expect(setup.accessibilityLabel?() == "Resume \(remaining)")
    navigation.inspect(.storage)
    await Task.yield()
    try capture(view, name: "storage-resume")
    #expect(control("storage.resume.gigaam-dev", in: view)?.isAccessibilityEnabled?() == true)
    #expect(control("storage.discard.gigaam-dev", in: view)?.isAccessibilityEnabled?() == true)
    #expect(control("storage.download.gigaam-dev", in: view) == nil)
    let obsolete = String(repeating: "0", count: 64)
    let broken = store.root.appending(path: ".tdtm-partial-schema_version-1-gigaam-\(location)-\(obsolete)")
    try FileManager.default.createDirectory(at: broken, withIntermediateDirectories: false)
    try Data("untouched".utf8).write(to: broken.appending(path: ".unexpected"))
    await library.refreshLocal()
    #expect(library.issue?.contains(ModelID.gigaam.name) == true)
    #expect(library.downloads == [partial])
    try capture(view, name: "storage-invalid-sibling")
    library.discard(partial, preferences: coordinator.preferences.value)
    await library.waitForUnload()
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    #expect(library.paused(.gigaamDev) == nil)
    #expect(!FileManager.default.fileExists(atPath: stage.path))
    #expect(try Data(contentsOf: broken.appending(path: ".unexpected")) == Data("untouched".utf8))
    #expect(control("storage.download.gigaam-dev", in: view)?.isAccessibilityEnabled?() == true)
}
