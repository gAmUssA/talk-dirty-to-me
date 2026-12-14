import Foundation
import Testing

@testable import DictationKit

@Test func gigaAMIsADownloadableSpeechChoice() throws {
    let engine = try #require(SpeechEngine.allCases.first { $0.name == "GigaAM Multilingual v2" })
    let model = try #require(engine.model)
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

private func fixtureCatalog(
    gigaFiles: [String] = ["sample.gguf"], qwenFiles: [String] = ["config.json", "dummy.safetensors"]
) throws -> ModelCatalog {
    let sources: [[String: Any]] = ModelID.allCases.map { model in
        let names =
            switch model {
            case .gigaam: gigaFiles
            case .qwen17: qwenFiles
            case .whisper: ["config.json", "dummy.safetensors", "tokenizer.json"]
            default: ["config.json", "dummy.safetensors"]
            }
        let files: [[String: Any]] = names.map { name in
            [
                "name": name, "bytes": 3,
                "sha256": "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
            ]
        }
        return [
            "engine": model.rawValue, "repository": "local/fixture",
            "revision": String(repeating: "a", count: 40), "files": files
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
        #expect(throws: StorageError.catalog) { try fixtureCatalog(gigaFiles: invalid) }
    }
    for invalid in [["model.gguf"], ["config.json", "dummy.safetensors", "model.gguf"]] {
        #expect(throws: StorageError.catalog) { try fixtureCatalog(qwenFiles: invalid) }
    }
}

@Test func gigaAMRequiresVerifiedRegularWeightsAndKeepsOtherModels() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = try fixtureStore(root: root)
    let manager = ModelManager(store: store)
    let fileManager = FileManager.default
    defer {
        do { try fileManager.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(throws: StorageError.missing(.gigaam)) { try store.verifiedGigaAMFile() }
    let folder = store.directory(.gigaam)
    let file = folder.appending(path: "sample.gguf")
    try fileManager.createDirectory(at: folder, withIntermediateDirectories: false)
    try Data("abc".utf8).write(to: file)
    #expect(try store.verifiedGigaAMFile() == file)
    try await manager.install(.gigaam)
    try Data("bad".utf8).write(to: file)
    #expect(throws: StorageError.checksum("sample.gguf")) { try store.verifiedGigaAMFile() }
    await #expect(throws: StorageError.checksum("sample.gguf")) { try await manager.install(.gigaam) }
    try Data("truncated".utf8).write(to: file)
    #expect(store.availability(.gigaam) == .damaged)
    try fileManager.removeItem(at: file)
    let other = store.directory(.qwen17).appending(path: "config.json")
    try fileManager.createSymbolicLink(at: file, withDestinationURL: other)
    #expect(throws: StorageError.invalidModel) { try store.verifiedGigaAMFile() }
    try fileManager.removeItem(at: file)
    try Data("abc".utf8).write(to: file)
    try Data().write(to: folder.appending(path: "extra.gguf"))
    #expect(throws: StorageError.invalidModel) { try store.verifiedGigaAMFile() }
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
