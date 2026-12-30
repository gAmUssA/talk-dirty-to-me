import Foundation
import Testing

@testable import DictationKit

@Test func tinyASRIsOneOptionalDownloadWithThreePinnedAssets() throws {
    let engine = try #require(SpeechEngine(rawValue: "tinyasr"))
    let model = try #require(engine.model)
    #expect(engine.name == "TinyASR")
    #expect(engine.languages == [.automatic, .keyboard, .english, .russian, .ukrainian])
    #expect(!engine.supportsPauseDetection)
    #expect(Preferences().speech == .qwen17)
    let catalog = try ModelCatalog()
    #expect(catalog.folder(model) == "tinyasr-0b8ad96c026b")
    #expect(catalog.bytes(model) == 39_215_792)
    let revision = "0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239"
    let files: [String: (Int64, String)] = [
        "en-ru-uk.tzf.gz": (33_400_935, "5215d4e6c90b9c119f1267862d83833ba5b6ea9c28c5df4ebefe4265e26f2f53"),
        "silero_vad.onnx.gz": (1_936_861, "4f4fd094f7d05a852d037c5c190c91fd2c0b87047f4f788da63ad7322e7fbc13"),
        "tinylid.bin.gz": (3_877_996, "40237963d6012b31ac8a62a3efe887f0a1a1a07ed6dd99bf0b3e48b739029876")
    ]
    let assets = try #require(catalog.assets[model])
    #expect(assets.count == files.count)
    for asset in assets {
        let file = try #require(files[asset.file.name])
        #expect(file.0 == asset.file.bytes)
        #expect(file.1 == asset.file.sha256)
        let root = "https://huggingface.co/TelegramMessenger/TinyASR/resolve/\(revision)/models/"
        #expect(asset.url.absoluteString == root + asset.file.name)
    }
}

@Test func tinyASRRejectsOtherSetsOfArchives() throws {
    let files = ["en-ru-uk.tzf.gz", "silero_vad.onnx.gz", "tinylid.bin.gz"]
    for index in files.indices {
        var subset = files
        subset.remove(at: index)
        #expect(throws: StorageError.catalog) { try fixtureCatalog(tinyFiles: subset) }
    }
    for invalid in [[], files + ["other.gz"], files + [files[1]], ["config.json", "tokens.safetensors"]] {
        #expect(throws: StorageError.catalog) { try fixtureCatalog(tinyFiles: invalid) }
    }
}

@Test func tinyASRRejectsACombinationOfModelRevisions() throws {
    let url = try #require(Bundle.module.url(forResource: "Models", withExtension: "json"))
    let data = try Data(contentsOf: url)
    var manifest = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var sources = try #require(manifest["sources"] as? [[String: Any]])
    let index = try #require(sources.firstIndex { $0["engine"] as? String == "tinyasr" })
    var other = sources[index]
    let files = try #require(other["files"] as? [[String: Any]])
    sources[index]["files"] = Array(files.dropLast())
    other["files"] = Array(files.suffix(1))
    other["revision"] = String(repeating: "b", count: 40)
    manifest["sources"] = sources + [other]
    let split = try JSONSerialization.data(withJSONObject: manifest)
    #expect(throws: StorageError.catalog) { try ModelCatalog(data: split) }
}

@Test func tinyASRVerificationStopsBeforeConsumingExcessBytes() throws {
    let file = try #require(try fixtureCatalog().assets[.tinyASR]?.first?.file)
    let manager = FileManager.default
    let url = manager.temporaryDirectory.appending(path: UUID().uuidString)
    try Data("abcd".utf8).write(to: url)
    defer {
        do { try manager.removeItem(at: url) } catch { Issue.record(error) }
    }
    let handle = try FileHandle(forReadingFrom: url)
    var collected = Data()
    #expect(throws: StorageError.checksum(file.name)) {
        try ModelStore.verify(handle, against: file) { collected.append($0) }
    }
    #expect(collected.count <= file.bytes)
    try handle.close()
}

@Test func tinyASRRequiresAnExactSingleGzipMember() throws {
    let source = Data([31, 139, 8, 0, 0, 0, 0, 0, 0, 19, 75, 76, 74, 6, 0, 194, 65, 36, 53, 3, 0, 0, 0])
    var gzip = source
    let expanded = try TinyASRPack.expand(&gzip, bytes: 3)
    #expect(expanded == Data("abc".utf8))
    for size in [-1, 0, 2, 4, 38_257_706] {
        #expect(throws: StorageError.invalidModel) { try TinyASRPack.expand(&gzip, bytes: size) }
    }
    var damaged = source
    damaged[15] ^= 1
    for input in [Data(), Data("abc".utf8), damaged, source.dropLast(), source + Data([0]), source + source] {
        var invalid = input
        #expect(throws: StorageError.invalidModel) { try TinyASRPack.expand(&invalid, bytes: 3) }
    }
}

@Test func tinyASRVerifiesTheArchiveBeforeDecompressingIt() throws {
    let manager = FileManager.default
    let root = manager.temporaryDirectory.appending(path: UUID().uuidString)
    let store = try ModelStore(root: root, catalog: fixtureCatalog())
    let folder = store.directory(.tinyASR)
    try manager.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try manager.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(throws: StorageError.missing(.tinyASR)) { try store.verifiedTinyASRPack() }
    try manager.createDirectory(at: folder, withIntermediateDirectories: false)
    let file = folder.appending(path: "en-ru-uk.tzf.gz")
    for asset in TinyASRAsset.allCases {
        try Data("abc".utf8).write(to: folder.appending(path: asset.rawValue))
    }
    #expect(throws: StorageError.invalidModel) { try store.verifiedTinyASRPack() }
    try Data("xyz".utf8).write(to: file)
    #expect(throws: StorageError.checksum("en-ru-uk.tzf.gz")) { try store.verifiedTinyASRPack() }
    let external = root.appending(path: "outside")
    try manager.moveItem(at: file, to: external)
    try manager.createSymbolicLink(at: file, withDestinationURL: external)
    #expect(throws: StorageError.invalidModel) { try store.verifiedTinyASRPack() }
    try manager.removeItem(at: file)
    try manager.linkItem(at: external, to: file)
    #expect(throws: StorageError.invalidModel) { try store.verifiedTinyASRPack() }
    #expect(try Data(contentsOf: external) == Data("xyz".utf8))
}

@Test func tinyASRAlwaysDecodesOneRecording() throws {
    var settings = Preferences()
    settings.speech = .tinyASR
    let voice = Array(repeating: Float(0.1), count: AudioClip.sampleRate * 26)
    let gap = Array(repeating: Float.zero, count: AudioClip.sampleRate * 3)
    let clip = try AudioClip(samples: voice + gap + voice)
    for language in settings.speech.languages {
        settings.language = language
        for split in [false, true] {
            settings.splitAtPauses = split
            let request = SpeechRequest(settings)
            #expect(request.decoding == .continuous)
            #expect(try request.segments(for: clip).count == 1)
            #expect(request.decoderHint(segmentCount: 1) == language.code)
        }
    }
}

@Test(arguments: [SpeechLanguage.automatic, .keyboard, .english, .russian, .ukrainian])
func tinyASRSettingsAndProfilesRequireRevisionTwelve(language: SpeechLanguage) throws {
    let domain = "tinyasr-test-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    var preferences = Preferences()
    func verify(_ value: Preferences, revision: Int) throws {
        try store.save(value)
        #expect(try store.load() == value)
        let data = try #require(defaults.data(forKey: PreferenceStore.key))
        var record = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(record["schema_version"] as? Int == revision)
        for invalid in [3, 10, 11, 12, 13] where invalid != revision {
            record["schema_version"] = invalid
            let damaged = try JSONSerialization.data(withJSONObject: record)
            defaults.set(damaged, forKey: PreferenceStore.key)
            #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
            #expect(defaults.data(forKey: PreferenceStore.key) == damaged)
        }
    }
    preferences.speech = .tinyASR
    preferences.language = language
    try verify(preferences, revision: 12)
    let profile = try DictationProfile(name: "Compact", settings: preferences)
    preferences = Preferences()
    preferences.profiles = try DictationProfiles([profile])
    try verify(preferences, revision: 12)
    try preferences.assign(profile, to: "example.notes")
    try verify(preferences, revision: 12)
    let chosen = try #require(preferences.profile(for: "example.notes")).applying(to: preferences)
    #expect(chosen.speech == .tinyASR)
    #expect(chosen.language == language)
    try preferences.removeProfile(profile)
    try verify(preferences, revision: 3)
}

@Test func tinyASRResumesAcrossAllThreeFilesAndRetriesOnlyTheCorruptDetector() async throws {
    let fixture = try DownloadFixture()
    defer { fixture.close() }
    let store = fixture.store
    let interrupted = StubServer { transfer in
        let url = try #require(transfer.request.url)
        #expect(url.deletingLastPathComponent().lastPathComponent == "models")
        if url.lastPathComponent == "en-ru-uk.tzf.gz" {
            try transfer.reply(200, content: "abc")
        } else {
            #expect(url.lastPathComponent == "silero_vad.onnx.gz")
            try transfer.reply(200, content: "a")
            throw URLError(.networkConnectionLost)
        }
    }
    await #expect(throws: URLError.self) {
        try await ModelManager(store: store, transport: interrupted).install(.tinyASR)
    }
    let partial = try #require(store.partialDownloads().first)
    #expect(partial.current && partial.bytes == 4)
    #expect(!store.installed(.tinyASR))
    let damaged = StubServer { transfer in
        let request = transfer.request
        if request.url?.lastPathComponent == "silero_vad.onnx.gz" {
            #expect(request.value(forHTTPHeaderField: "Range") == "bytes=1-")
            #expect(request.value(forHTTPHeaderField: "Accept-Encoding") == "identity")
            try transfer.reply(206, range: "bytes 1-2/3", content: "bc")
        } else {
            #expect(request.url?.lastPathComponent == "tinylid.bin.gz")
            #expect(request.value(forHTTPHeaderField: "Range") == nil)
            try transfer.reply(200, content: "xyz")
        }
    }
    await #expect(throws: StorageError.corruptDownload("tinylid.bin.gz")) {
        try await ModelManager(store: store, transport: damaged).install(.tinyASR, resuming: partial)
    }
    #expect(!store.installed(.tinyASR))
    let retry = try #require(store.partialDownloads().first)
    #expect(retry.current && retry.bytes == 6)
    let repair = StubServer { transfer in
        #expect(transfer.request.url?.lastPathComponent == "tinylid.bin.gz")
        #expect(transfer.request.value(forHTTPHeaderField: "Range") == nil)
        try transfer.reply(200, content: "abc")
    }
    try await ModelManager(store: store, transport: repair).install(.tinyASR, resuming: retry)
    #expect(try store.verifiedDirectory(.tinyASR) == store.directory(.tinyASR))
    #expect(try store.partialDownloads().isEmpty)
}
