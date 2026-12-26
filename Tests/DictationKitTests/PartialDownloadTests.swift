import Foundation
import Synchronization
import Testing

@testable import DictationKit

private struct StubServer: ModelTransport {
    let send: @Sendable (ModelTransfer) async throws -> Void

    func fetch(_ transfer: ModelTransfer) async throws { try await send(transfer) }

    static let forbidden = Self { _ in
        Issue.record("Unexpected network request")
        throw StorageError.transfer
    }

    static let complete = Self { transfer in
        try transfer.reply(200, content: "abc")
    }

    static let interrupt = Self { transfer in
        try transfer.reply(200, content: "a")
        throw URLError(.networkConnectionLost)
    }
}

extension ModelTransfer {
    fileprivate func reply(
        _ status: Int, range: String? = nil, content: String,
        headers: [String: String] = [:], url: URL? = nil
    ) throws {
        var fields = headers
        fields["Content-Range"] = range
        let endpoint = try #require(url ?? request.url)
        let response = try #require(
            HTTPURLResponse(url: endpoint, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields))
        try accept(response)
        try append(Data(content.utf8))
    }
}

private struct DownloadFixture {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store: ModelStore
    init() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        store = try ModelStore(root: root, catalog: fixtureCatalog())
    }

    func close() {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }

    func partial(using server: StubServer = .interrupt) async throws -> PartialDownload {
        let manager = ModelManager(store: store, transport: server)
        await #expect(throws: URLError.self) { try await manager.install(.gigaam) }
        #expect(store.availability(.gigaam) == .missing)
        return try #require(store.partialDownloads().first)
    }

    func file(_ download: PartialDownload) -> URL {
        root.appending(path: download.id).appending(path: "sample.gguf")
    }
}

@Test func installReportsVerificationBeforePublishingOrReusingFiles() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let events = Mutex([String]())
    let manager = ModelManager(store: store, transport: StubServer.complete)
    for existing in [false, true] {
        try await manager.install(
            .gigaam,
            verifying: {
                #expect(store.installed(.gigaam) == existing)
                events.withLock { $0.append("checking") }
            },
            progress: { value in
                if value == 1 {
                    #expect(store.installed(.gigaam))
                    events.withLock { $0.append("published") }
                }
            })
        #expect(events.withLock { $0 } == ["checking", "published"])
        events.withLock { $0.removeAll() }
    }
}

@Test func incompleteAndCorruptDownloadsNeverAnnounceInstallation() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let events = Mutex([String]())
    let verify: @Sendable () -> Void = { events.withLock { $0.append("checking") } }
    let report: ModelProgress = { value in
        if value == 1 { events.withLock { $0.append("published") } }
    }
    let manager = ModelManager(store: fixture.store, transport: StubServer.interrupt)
    await #expect(throws: URLError.self) {
        try await manager.install(.gigaam, verifying: verify, progress: report)
    }
    #expect(events.withLock { $0.isEmpty })
    let saved = try #require(fixture.store.partialDownloads().first)
    try Data("bad".utf8).write(to: fixture.file(saved))
    await #expect(throws: StorageError.corruptDownload("sample.gguf")) {
        try await manager.install(.gigaam, resuming: saved, verifying: verify, progress: report)
    }
    #expect(events.withLock { $0 } == ["checking"])
    #expect(!fixture.store.installed(.gigaam))
}

@Test func downloadResumesOnlyTheUnfinishedFileAndReportsVerifiedCompletion() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let first = StubServer { request in
        if request.request.url?.lastPathComponent == "config.json" {
            try request.reply(200, content: "abc")
        } else {
            try request.reply(200, content: "a")
            throw URLError(.networkConnectionLost)
        }
    }
    await #expect(throws: URLError.self) {
        try await ModelManager(store: store, transport: first).install(.qwen17)
    }
    let saved = try #require(store.partialDownloads().first)
    #expect(saved.current && saved.bytes == 4)
    #expect(!store.installed(.qwen17))
    let resume = StubServer { transfer in
        #expect(transfer.request.url?.lastPathComponent == "dummy.safetensors")
        #expect(transfer.request.value(forHTTPHeaderField: "Range") == "bytes=1-")
        #expect(transfer.request.value(forHTTPHeaderField: "Accept-Encoding") == "identity")
        let redirected = URLRequest(url: try #require(URL(string: "https://cdn.invalid/file")))
        #expect(transfer.redirect(redirected)?.value(forHTTPHeaderField: "Range") == "bytes=1-")
        let insecure = URLRequest(url: try #require(URL(string: "http://cdn.invalid/file")))
        #expect(transfer.redirect(insecure) == nil)
        try transfer.reply(206, range: "bytes 1-2/3", content: "bc", headers: ["Content-Length": "2"])
    }
    let manager = ModelManager(store: store, transport: resume, freeSpace: { _ in 2 })
    let progress = Mutex([Double]())
    try await manager.install(.qwen17, resuming: saved) { value in progress.withLock { $0.append(value) } }
    let events = progress.withLock { $0 }
    #expect(events.first == 4.0 / 6.0)
    #expect(events.last == 1)
    #expect(events.dropLast().allSatisfy { $0 < 1 })
    #expect(try store.verifiedDirectory(.qwen17) == store.directory(.qwen17))
    #expect(try store.partialDownloads().isEmpty)
    await #expect(throws: StorageError.conflict) { try await manager.discard(saved) }
    #expect(store.installed(.qwen17))
}

@Test func downloadRejectsInconsistentResponsesBeforeAppending() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let saved = try await fixture.partial()
    let cases: [StubServer] = [
        StubServer { try $0.reply(206, range: "bytes 0-2/3", content: "bc") },
        StubServer { try $0.reply(206, range: "bytes 1-1/3", content: "b") },
        StubServer { try $0.reply(206, range: "bytes 1-2/4", content: "bc") },
        StubServer { try $0.reply(206, content: "bc") },
        StubServer { try $0.reply(416, range: "bytes */3", content: "") },
        StubServer {
            try $0.reply(206, range: "bytes 1-2/3", content: "bc", headers: ["Content-Encoding": "gzip"])
        },
        StubServer { try $0.reply(206, range: "bytes 1-2/3", content: "bc", headers: ["Content-Length": "3"]) },
        StubServer { try $0.reply(206, range: "bytes 1-2/3", content: "bcd") },
        StubServer { try $0.reply(200, range: "bytes 1-2/3", content: "bc") },
        StubServer { try $0.reply(200, content: "bc", headers: ["Content-Length": "2"]) },
        StubServer { try $0.reply(404, content: "") },
        StubServer { transfer in
            try transfer.reply(
                206, range: "bytes 1-2/3", content: "bc", url: URL(string: "http://models.invalid/file"))
        }
    ]
    for server in cases {
        let manager = ModelManager(store: fixture.store, transport: server)
        await #expect(throws: StorageError.transfer) { try await manager.install(.gigaam, resuming: saved) }
        #expect(try Data(contentsOf: fixture.file(saved)) == Data("a".utf8))
        #expect(!fixture.store.installed(.gigaam))
    }
    let restart = ModelManager(store: fixture.store, transport: StubServer.complete)
    try await restart.install(.gigaam, resuming: saved)
    #expect(try fixture.store.verifiedDirectory(.gigaam) == fixture.store.directory(.gigaam))
}

@Test func downloadChecksFreeSpaceAndRejectsCorruptCompletePartials() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let full = ModelManager(store: store, transport: StubServer.forbidden, freeSpace: { _ in 1 })
    await #expect(throws: StorageError.space(2)) { try await full.install(.gigaam) }
    #expect(try store.partialDownloads().isEmpty)
    let saved = try await fixture.partial()
    await #expect(throws: StorageError.space(1)) { try await full.install(.gigaam, resuming: saved) }
    let file = fixture.file(saved)
    #expect(try Data(contentsOf: file) == Data("a".utf8))
    try Data("bad".utf8).write(to: file)
    await #expect(throws: StorageError.corruptDownload("sample.gguf")) { try await full.install(.gigaam) }
    #expect(!store.installed(.gigaam))
    #expect(!FileManager.default.fileExists(atPath: file.path))
    try Data("abc".utf8).write(to: file)
    try await full.install(.gigaam)
    #expect(try store.verifiedDirectory(.gigaam) == store.directory(.gigaam))
}

@Test func downloadCancellationSerializesWritersAndExplicitDiscardRemovesOnlyThePartial() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let started = AsyncStream.makeStream(of: Void.self)
    let pending = AsyncStream.makeStream(of: Void.self)
    defer { pending.continuation.finish() }
    let blocked = StubServer { transfer in
        try transfer.reply(200, content: "a")
        started.continuation.yield()
        started.continuation.finish()
        for await _ in pending.stream { break }
        try Task.checkCancellation()
    }
    let manager = ModelManager(store: store, transport: blocked)
    let task = Task {
        defer { started.continuation.finish() }
        try await manager.install(.gigaam)
    }
    defer { task.cancel() }
    var events = started.stream.makeAsyncIterator()
    #expect(await events.next() != nil)
    let partial = try #require(store.partialDownloads().first)
    let other = ModelManager(store: store, transport: StubServer.forbidden)
    await #expect(throws: StorageError.conflict) { try await manager.discard(partial) }
    await #expect(throws: StorageError.conflict) { try await other.install(.gigaam) }
    await #expect(throws: StorageError.conflict) { try await other.discard(partial) }
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    #expect(try store.partialDownloads().first?.bytes == 1)
    try await ModelManager(store: store, transport: StubServer.complete).install(.gigaamDev)
    try await other.discard(partial)
    #expect(try store.partialDownloads().isEmpty)
    #expect(try store.verifiedGigaAMFile(.gigaamDev).lastPathComponent == "sample.gguf")
}

@Test func downloadRefusesReplacementAtTheSamePathAndKeepsTheOldBytes() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let old = fixture.root.appendingPathExtension("detached")
    let saved = try await fixture.partial()
    let manager = ModelManager(store: store, transport: StubServer.forbidden)
    let files = FileManager.default
    try files.moveItem(at: fixture.root, to: old)
    defer {
        do { try files.removeItem(at: old) } catch { Issue.record(error) }
    }
    await #expect(throws: StorageError.offline) { try await manager.install(.gigaam, resuming: saved) }
    try files.createDirectory(at: fixture.root, withIntermediateDirectories: false)
    try files.copyItem(at: old.appending(path: saved.id), to: fixture.root.appending(path: saved.id))
    #expect(try store.partialDownloads().isEmpty)
    await #expect(throws: StorageError.offline) { try await manager.install(.gigaam, resuming: saved) }
    await #expect(throws: StorageError.conflict) { try await manager.discard(saved) }
    #expect(try Data(contentsOf: fixture.file(saved)) == Data("a".utf8))
    #expect(try files.contentsOfDirectory(atPath: fixture.root.path) == [saved.id])
}

@Test func downloadRejectsRedirectedOutputWhenTheVolumeChangesDuringTransfer() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let old = store.root.appendingPathExtension("detached")
    let files = FileManager.default
    let server = StubServer { transfer in
        try FileManager.default.moveItem(at: store.root, to: old)
        try FileManager.default.createDirectory(at: store.root, withIntermediateDirectories: false)
        try transfer.reply(200, content: "abc")
    }
    defer {
        do { try files.removeItem(at: old) } catch { Issue.record(error) }
    }
    await #expect(throws: StorageError.offline) {
        try await ModelManager(store: store, transport: server).install(.gigaam)
    }
    #expect(try files.contentsOfDirectory(atPath: store.root.path).isEmpty)
    let moved = ModelStore(root: old, catalog: store.catalog)
    #expect(try moved.partialDownloads().first?.bytes == 3)
    #expect(!moved.installed(.gigaam))
}

@Test func downloadRejectsLinksAndPreservesTheFileTheyPointTo() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let saved = try await fixture.partial()
    let manager = ModelManager(store: fixture.store, transport: StubServer.forbidden)
    let files = FileManager.default
    let target = fixture.root.appending(path: "other")
    let file = fixture.file(saved)
    try Data("a".utf8).write(to: target)
    try files.removeItem(at: file)
    try files.createSymbolicLink(at: file, withDestinationURL: target)
    await #expect(throws: StorageError.invalidPartial) { try await manager.install(.gigaam) }
    await #expect(throws: StorageError.invalidPartial) { try await manager.discard(saved) }
    try files.removeItem(at: file)
    try files.linkItem(at: target, to: file)
    await #expect(throws: StorageError.invalidPartial) { try await manager.install(.gigaam) }
    await #expect(throws: StorageError.invalidPartial) { try await manager.discard(saved) }
    #expect(try Data(contentsOf: target) == Data("a".utf8))
    try files.removeItem(at: file)
    let stage = file.deletingLastPathComponent()
    try files.removeItem(at: stage)
    try files.createSymbolicLink(at: stage, withDestinationURL: fixture.root)
    await #expect(throws: StorageError.invalidPartial) { try await manager.install(.gigaam) }
    #expect(try Data(contentsOf: target) == Data("a".utf8))
}

@Test func downloadDamageDoesNotPreventDiscardingOtherVerifiedPartials() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let broken = try await fixture.partial()
    let manager = ModelManager(store: fixture.store, transport: StubServer.interrupt)
    await #expect(throws: URLError.self) { try await manager.install(.gigaamDev) }
    let valid = try #require(fixture.store.partialDownloads().first { $0.model == .gigaamDev })
    let invalid = fixture.file(broken)
    try Data("unexpected".utf8).write(to: invalid)
    #expect(throws: StorageError.invalidPartial) { try fixture.store.partialDownloads() }
    var issues = [ModelID]()
    let usable = try fixture.store.partialDownloads { model, id in
        #expect(id == broken.id)
        issues.append(model)
    }
    #expect(issues == [.gigaam] && usable == [valid])
    await #expect(throws: StorageError.invalidPartial) { try await manager.discard(broken) }
    try await manager.discard(valid)
    #expect(!FileManager.default.fileExists(atPath: fixture.file(valid).path))
    #expect(try Data(contentsOf: invalid) == Data("unexpected".utf8))
}

@Test func downloadPinsFullRevisionsAndDigestsAndPreservesEarlierInstalls() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let saved = try await fixture.partial()
    let newRevision = String(repeating: "a", count: 39) + "b"
    let alternatives = [
        try fixtureCatalog(revision: newRevision),
        try fixtureCatalog(digests: [.gigaam: String(repeating: "2", count: 64)])
    ]
    for catalog in alternatives {
        let other = ModelStore(root: fixture.root, catalog: catalog)
        let manager = ModelManager(store: other, transport: StubServer.forbidden)
        let observed = try #require(other.partialDownloads().first)
        #expect(!observed.current)
        await #expect(throws: StorageError.offline) { try await manager.install(.gigaam, resuming: saved) }
    }
    let first = ModelManager(store: fixture.store, transport: StubServer.complete)
    try await first.install(.gigaam)
    let update = try ModelStore(
        root: fixture.root, catalog: fixtureCatalog(revision: String(repeating: "c", count: 40)))
    let second = ModelManager(store: update, transport: StubServer.interrupt)
    await #expect(throws: URLError.self) { try await second.install(.gigaam) }
    #expect(try fixture.store.verifiedGigaAMFile().lastPathComponent == "sample.gguf")
    #expect(!update.installed(.gigaam))
    let obsolete = try #require(fixture.store.partialDownloads().first)
    #expect(!obsolete.current)
    try await first.discard(obsolete)
    #expect(try fixture.store.verifiedGigaAMFile().lastPathComponent == "sample.gguf")
}

@Test func downloadVerifiesEarlierFilesAgainBeforePublishingTheDirectory() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let server = StubServer { transfer in
        try transfer.reply(200, content: "abc")
        guard transfer.request.url?.lastPathComponent == "dummy.safetensors" else { return }
        let partial = try #require(store.partialDownloads().first)
        try Data("bad".utf8).write(to: store.root.appending(path: partial.id).appending(path: "config.json"))
    }
    let manager = ModelManager(store: store, transport: server)
    await #expect(throws: StorageError.corruptDownload("config.json")) { try await manager.install(.qwen17) }
    #expect(!store.installed(.qwen17))
    #expect(try store.partialDownloads().first?.bytes == 3)
}
