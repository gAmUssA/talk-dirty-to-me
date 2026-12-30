import Foundation
import Testing

@testable import DictationKit

@Test func gigaAMIsADownloadableSpeechChoice() throws {
    let engine = try #require(SpeechEngine.allCases.first { $0.name == "GigaAM Multilingual v2" })
    let model = try #require(engine.model)
    #expect(model.gigaAMVariant == .multilingualV2)
    let catalog = try ModelCatalog()
    #expect(model.rawValue == "gigaam")
    #expect(ModelID.allCases.contains(model))
    #expect(catalog.folder(model) == "gigaam-900498822f13")
    #expect(catalog.bytes(model) == 827_548_800)
    let assets = try #require(catalog.assets[model])
    #expect(assets.count == 1)
    let asset = try #require(assets.first)
    #expect(asset.file.name == "gigaam-multilingual-v2-e2e-rnnt-Q8_0.gguf")
    #expect(asset.file.sha256 == "7918692c4479aef98a73df426df7d0487919676880f5ce667d8c484413cfaf03")
    #expect(asset.url.scheme == "https")
    #expect(asset.url.host == "huggingface.co")
    #expect(asset.url.path.contains("/handy-computer/gigaam-multilingual-v2-e2e-rnnt-gguf/resolve/"))
    #expect(asset.url.path.contains("/900498822f139362454a97a487a9e9778ca57b01/"))
}

@Test(arguments: ["gigaam-dev", "gigaam-dev-10k"])
func gigaAMDevPinsSeparateOptionalDownloads(id: String) throws {
    let speech = try #require(SpeechEngine(rawValue: id))
    let model = try #require(speech.model)
    #expect(model.gigaAMVariant == .bilingualV4)
    let extended = id.hasSuffix("-10k")
    let file = extended ? "GigaAM-Dev-10K-Q8_0.gguf" : "GigaAM-Dev-Q8_0.gguf"
    let digest =
        extended
        ? "357dd506d0b4420600d8167e0beccdfceadc522a018622a406a3a03d9d22cc85"
        : "058bf20a7e3ad2184b25178aa4ec00fcaf6f7622d4563641521d0e98f6b7448b"
    let catalog = try ModelCatalog()
    let assets = try #require(catalog.assets[model])
    let asset = try #require(assets.first)
    #expect(assets.count == 1)
    #expect(model.rawValue == id)
    #expect(speech.name == (extended ? "GigaAM-Dev 10K (Experimental)" : "GigaAM-Dev"))
    #expect(catalog.folder(model) == "\(id)-102584fc3d28")
    #expect(catalog.bytes(model) == 255_076_352)
    #expect(asset.file.name == file)
    #expect(asset.file.sha256 == digest)
    let revision = "102584fc3d286fb9bbfdffdec223141fe8000a2f"
    #expect(
        asset.url.absoluteString == "https://huggingface.co/alesha-pro/GigaAM-Dev-GGUF/resolve/\(revision)/\(file)")
}

@Test func catalogPinsAllAssets() throws {
    let catalog = try ModelCatalog()
    #expect(Set(catalog.assets.keys) == Set(ModelID.allCases))
    #expect(catalog.bytes(.qwen17) > 1_000_000_000)
    #expect(catalog.bytes(.parakeet) == 1_254_475_349)
    #expect(catalog.folder(.parakeet) == "parakeet-b75efa09c5f4")
    #expect(catalog.assets[.whisper]?.contains { $0.file.name == "tokenizer.json" } == true)
    #expect(throws: StorageError.catalog) {
        try ModelCatalog(data: Data(#"{"version":1,"sources":[]}"#.utf8))
    }
}

@Test func disconnectedFolderNeverFallsBack() async throws {
    let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let location = ModelLocation(base: base)
    let folder = try location.load()
    let root = try location.select(folder)
    try FileManager.default.removeItem(at: root)
    #expect(try location.load() == root)
    let manager = try ModelManager(store: ModelStore(root: location.load(), catalog: ModelCatalog()))
    await #expect(throws: StorageError.offline) { try await manager.install(.qwen17) }
    #expect(!FileManager.default.fileExists(atPath: root.path))
    try Data(#"{"version":2,"path":"/lost"}"#.utf8).write(to: base.appendingPathComponent("storage.json"))
    #expect(throws: StorageError.location) { try location.load() }
    try FileManager.default.removeItem(at: base)
}

@Test func checksumAcceptsOnlyCorrectFile() throws {
    let file = ModelCatalog.File(
        name: "model", bytes: 3,
        sha256: "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try Data("abc".utf8).write(to: url)
    try ModelStore.verify(url, against: file)
    try Data("bad".utf8).write(to: url)
    #expect(throws: StorageError.checksum("model")) { try ModelStore.verify(url, against: file) }
    try FileManager.default.removeItem(at: url)
}

func fixtureCatalog(
    gigaFiles: [ModelID: [String]] = [:], qwenFiles: [String] = ["config.json", "dummy.safetensors"],
    tinyFiles: [String] = ["en-ru-uk.tzf.gz", "silero_vad.onnx.gz", "tinylid.bin.gz"],
    digests: [ModelID: String] = [:], revision: String = String(repeating: "a", count: 40)
) throws -> ModelCatalog {
    let sources: [[String: Any]] = ModelID.allCases.map { model in
        let names =
            switch model {
            case .gigaam, .gigaamDev, .gigaamDev10K: gigaFiles[model] ?? ["sample.gguf"]
            case .tinyASR: tinyFiles
            case .qwen17: qwenFiles
            case .whisper: ["config.json", "dummy.safetensors", "tokenizer.json"]
            default: ["config.json", "dummy.safetensors"]
            }
        let files: [[String: Any]] = names.map { name in
            [
                "name": name, "bytes": 3,
                "sha256": digests[model] ?? "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
            ]
        }
        return [
            "engine": model.rawValue, "repository": "local/fixture",
            "revision": revision, "files": files
        ]
    }
    let data = try JSONSerialization.data(withJSONObject: ["version": 1, "sources": sources])
    return try ModelCatalog(data: data)
}

private func fixtureStore(root: URL) throws -> ModelStore {
    let store = ModelStore(root: root, catalog: try fixtureCatalog())
    let folder = store.directory(.qwen17)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for name in ["config.json", "dummy.safetensors"] {
        try Data("abc".utf8).write(to: folder.appending(path: name))
    }
    return store
}

@Test func ggufIsRestrictedToOneGigaAMWeight() throws {
    _ = try fixtureCatalog()
    for invalid in [
        ["wrong.bin"], ["model.gguf", "other.gguf"], ["config.json", "dummy.safetensors"],
        ["config.json", "model.gguf"], ["../escape.gguf"]
    ] {
        for model in [ModelID.gigaam, .gigaamDev, .gigaamDev10K] {
            #expect(throws: StorageError.catalog) { try fixtureCatalog(gigaFiles: [model: invalid]) }
        }
    }
    for invalid in [["model.gguf"], ["config.json", "dummy.safetensors", "model.gguf"]] {
        #expect(throws: StorageError.catalog) { try fixtureCatalog(qwenFiles: invalid) }
    }
}

@Test func equalSizeDeveloperWeightsAreNotInterchangeable() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let catalog = try fixtureCatalog(
        digests: [.gigaamDev10K: "3608bca1e44ea6c4d268eb6db02260269892c0b42b86bbf1e77a6fa16c3c9282"])
    let store = ModelStore(root: root, catalog: catalog)
    let files: [ModelID: Data] = [.gigaamDev: Data("abc".utf8), .gigaamDev10K: Data("xyz".utf8)]
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    for (model, bytes) in files {
        try FileManager.default.createDirectory(at: store.directory(model), withIntermediateDirectories: false)
        try bytes.write(to: store.directory(model).appending(path: "sample.gguf"))
    }
    for (model, bytes) in files {
        let other: ModelID = model == .gigaamDev ? .gigaamDev10K : .gigaamDev
        let file = try store.verifiedGigaAMFile(model)
        let sibling = try store.verifiedGigaAMFile(other)
        try Data(contentsOf: sibling).write(to: file)
        #expect(throws: StorageError.checksum("sample.gguf")) { try store.verifiedGigaAMFile(model) }
        #expect(try store.verifiedGigaAMFile(other) == sibling)
        try bytes.write(to: file)
        #expect(try store.verifiedGigaAMFile(model) == file)
    }
}

@Test(arguments: [ModelID.gigaam, .gigaamDev, .gigaamDev10K])
func gigaAMRequiresVerifiedRegularWeightsAndKeepsOtherModels(model: ModelID) async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = try fixtureStore(root: root)
    let manager = ModelManager(store: store)
    let fileManager = FileManager.default
    defer {
        do { try fileManager.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(throws: StorageError.catalog) { try store.verifiedGigaAMFile(.qwen17) }
    #expect(throws: StorageError.missing(model)) { try store.verifiedGigaAMFile(model) }
    let folder = store.directory(model)
    let file = folder.appending(path: "sample.gguf")
    try fileManager.createDirectory(at: folder, withIntermediateDirectories: false)
    try Data("abc".utf8).write(to: file)
    #expect(try store.verifiedGigaAMFile(model) == file)
    if model == .gigaam {
        #expect(try store.verifiedGigaAMFile() == file)
    } else {
        #expect(throws: StorageError.missing(.gigaam)) { try store.verifiedGigaAMFile() }
    }
    try await manager.install(model)
    try Data("bad".utf8).write(to: file)
    #expect(throws: StorageError.checksum("sample.gguf")) { try store.verifiedGigaAMFile(model) }
    await #expect(throws: StorageError.checksum("sample.gguf")) { try await manager.install(model) }
    try Data("truncated".utf8).write(to: file)
    #expect(store.availability(model) == .damaged)
    try fileManager.removeItem(at: file)
    let other = store.directory(.qwen17).appending(path: "config.json")
    try fileManager.createSymbolicLink(at: file, withDestinationURL: other)
    #expect(throws: StorageError.invalidModel) { try store.verifiedGigaAMFile(model) }
    try fileManager.removeItem(at: file)
    try Data("abc".utf8).write(to: file)
    try Data().write(to: folder.appending(path: "extra.gguf"))
    #expect(throws: StorageError.invalidModel) { try store.verifiedGigaAMFile(model) }
    #expect(try store.verifiedDirectory(.qwen17) == store.directory(.qwen17))
}

@Test func installedRequiresReadableDirectoryEvenWhenFileSizesAreAvailable() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = try fixtureStore(root: root)
    let folder = store.directory(.qwen17)
    let manager = FileManager.default
    defer {
        do {
            try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
            try manager.removeItem(at: root)
        } catch { Issue.record(error) }
    }
    #expect(store.installed(.qwen17))
    #expect(try store.verifiedDirectory(.qwen17) == folder)
    try store.requireInstalled(.qwen17)
    #expect(throws: StorageError.missing(.parakeet)) { try store.requireInstalled(.parakeet) }
    try manager.setAttributes([.posixPermissions: 0o100], ofItemAtPath: folder.path)
    let attributes = try manager.attributesOfItem(atPath: folder.appending(path: "config.json").path)
    #expect(attributes[.size] as? Int == 3)
    #expect(!store.installed(.qwen17))
    #expect(store.availability(.qwen17) == .inaccessible)
    #expect(throws: StorageError.noAccess) { try store.requireInstalled(.qwen17) }
    try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path)
    #expect(store.installed(.qwen17))
}

@Test func generatedTokenizerCannotRedirectToAnotherFile() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = try fixtureStore(root: root)
    let folder = store.directory(.qwen17)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(store.availability(.qwen17) == .installed)
    let generated = folder.appending(path: "tokenizer.json")
    try FileManager.default.createSymbolicLink(
        at: generated, withDestinationURL: folder.appending(path: "config.json"))
    #expect(throws: StorageError.invalidModel) { try store.verifiedDirectory(.qwen17) }
    try FileManager.default.removeItem(at: generated)
    try Data("{}".utf8).write(to: generated)
    #expect(throws: StorageError.invalidModel) { try store.verifiedDirectory(.qwen17) }
    try FileManager.default.removeItem(at: generated)
    try Data("extra".utf8).write(to: folder.appending(path: "unlisted.safetensors"))
    #expect(!store.installed(.qwen17))
    #expect(store.availability(.qwen17) == .damaged)
    #expect(throws: StorageError.invalidModel) { try store.requireInstalled(.qwen17) }
    #expect(throws: StorageError.invalidModel) { try store.verifiedDirectory(.qwen17) }
}

@Test func tokenizerNormalizationIsLocalToTheAddedTokens() throws {
    let first = Data("  \"added_tokens\": [{\"id\":1,\"text\":\"ok\"}],\n{\"vocab\":\"a\"}".utf8)
    let reordered = Data("  \"added_tokens\": [{\"text\":\"ok\",\"id\":1}],\n{\"vocab\":\"a\"}".utf8)
    let altered = Data("  \"added_tokens\": [{\"id\":1,\"text\":\"ok\"}],\n{\"vocab\":\"b\"}".utf8)
    let digest = try ModelStore.tokenizerDigest(first)
    #expect(try ModelStore.tokenizerDigest(reordered) == digest)
    #expect(try ModelStore.tokenizerDigest(altered) != digest)
    for invalid in ["", "  \"added_tokens\": [", "  \"added_tokens\": {},\n", "  \"added_tokens\": text,\n"] {
        #expect(throws: StorageError.invalidModel) { try ModelStore.tokenizerDigest(Data(invalid.utf8)) }
    }
}
