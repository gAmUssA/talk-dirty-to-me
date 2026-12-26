import DictationKit
import Foundation
import Testing

@MainActor @Test func transferProgressSeparatesConnectingVerificationAndPublication() {
    let first = ModelDownload(.gigaam, saved: 0, total: 1000)
    #expect(first.caption == "Connecting…")
    first.advance(0.999)
    #expect(!first.verifying)
    #expect(first.caption == 0.99.formatted(.percent))
    first.verify()
    first.advance(0.1)
    #expect(first.progress == 0.999)
    #expect(first.caption == "Verifying…")
    let retry = ModelDownload(.gigaam, saved: 400, total: 1000)
    first.advance(1)
    #expect(first.caption == "Finishing…")
    #expect(retry.progress == 0.4)
    #expect(!retry.verifying)
}

@Test func transferActionsReflectRemainingBytes() {
    let full = DownloadOffer(total: 1000, saved: nil)
    #expect(full.action == .download)
    #expect(full.savedDetail == nil)
    #expect(full.label == "Download " + ByteCountFormatter.string(fromByteCount: 1000, countStyle: .file))
    let paused = DownloadOffer(total: 1000, saved: 250)
    #expect(paused.action == .resume)
    #expect(paused.label == "Resume " + ByteCountFormatter.string(fromByteCount: 750, countStyle: .file))
    let checking = DownloadOffer(total: 1000, saved: 1000)
    #expect(checking.action == .verify)
    #expect(checking.label == "Verify")
    let size = ByteCountFormatter.string(fromByteCount: 1000, countStyle: .file)
    #expect(checking.savedDetail == "\(size) saved · Ready to verify")
}

@MainActor @Test func closingBeforeFirstTransferSuppressesCompletion() async throws {
    let fixture = try GuideFixture()
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let library = coordinator.library
    #expect(library.offer(for: .gigaam) == nil)
    await library.refreshLocal()
    let before = coordinator.preferences.value
    #expect(library.offer(for: .gigaam)?.action == .download)
    library.install(.gigaam, preferences: before)
    #expect(library.offer(for: .gigaam) == nil)
    #expect(library.download?.model == .gigaam)
    library.close()
    await library.waitForUnload()
    #expect(library.download == nil)
    #expect(library.recentInstall == nil)
    #expect(coordinator.preferences.value == before)
}
