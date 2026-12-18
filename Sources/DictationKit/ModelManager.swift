import CryptoKit
import Foundation
import Synchronization

public typealias ModelProgress = @Sendable (_ fraction: Double) -> Void

final class DownloadProgress: NSObject, URLSessionTaskDelegate {
    private let observation = Mutex<NSKeyValueObservation?>(nil)
    private let update: @Sendable (Int64) -> Void

    init(_ update: @escaping @Sendable (Int64) -> Void) {
        self.update = update
    }

    // Async downloads can finish without any download delegate progress callbacks.
    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        observation.withLock { token in
            token = task.observe(\.countOfBytesReceived, options: [.old, .new]) { [update] _, change in
                guard let received = change.newValue, let previous = change.oldValue,
                    received / 1_048_576 > previous / 1_048_576
                else { return }
                update(received)
            }
        }
    }
}

public struct ModelStore: Sendable {
    public let root: URL
    public let catalog: ModelCatalog

    public init(root: URL, catalog: ModelCatalog) {
        self.root = root
        self.catalog = catalog
    }

    public func directory(_ id: ModelID) -> URL {
        root.appendingPathComponent(catalog.folder(id), isDirectory: true)
    }

    public enum Availability: String, Sendable {
        case installed, missing, damaged, inaccessible
    }

    public func availability(_ id: ModelID) -> Availability {
        do {
            _ = try inspect(id)
            return .installed
        } catch StorageError.missing {
            return .missing
        } catch StorageError.invalidModel {
            return .damaged
        } catch {
            return .inaccessible
        }
    }

    public func requireInstalled(_ id: ModelID) throws {
        guard ModelLocation.available(root) else { throw StorageError.offline }
        switch availability(id) {
        case .installed: return
        case .inaccessible: throw StorageError.noAccess
        case .missing: throw StorageError.missing(id)
        case .damaged: throw StorageError.invalidModel
        }
    }

    public func installed(_ id: ModelID) -> Bool { availability(id) == .installed }

    private func inspect(_ id: ModelID) throws -> URL? {
        let folder = directory(id)
        let info: URLResourceValues
        do {
            info = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            throw StorageError.missing(id)
        }
        guard info.isDirectory == true, info.isSymbolicLink == false else { throw StorageError.invalidModel }
        let files = catalog.assets[id, default: []].map(\.file)
        let expected = Set(files.map(\.name))
        let actual = Set(try FileManager.default.contentsOfDirectory(atPath: folder.path))
        var allowed = expected.union([".DS_Store"])
        if id == .qwen17 || id == .qwen06 { allowed.insert("tokenizer.json") }
        guard expected.isSubset(of: actual), actual.isSubset(of: allowed) else {
            throw StorageError.invalidModel
        }
        for file in files {
            let url = folder.appendingPathComponent(file.name)
            let size = try Self.regularFileSize(url)
            guard size == file.bytes else { throw StorageError.invalidModel }
        }
        guard id == .qwen17 || id == .qwen06, actual.contains("tokenizer.json") else { return nil }
        let cache = folder.appendingPathComponent("tokenizer.json")
        guard try Self.regularFileSize(cache) <= 8_388_608 else { throw StorageError.invalidModel }
        return cache
    }

    private static func regularFileSize(_ url: URL) throws -> Int64 {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink == false, let size = values.fileSize
        else { throw StorageError.invalidModel }
        guard FileManager.default.isReadableFile(atPath: url.path) else { throw StorageError.noAccess }
        return Int64(size)
    }

    public func verifiedDirectory(_ id: ModelID) throws -> URL {
        guard ModelLocation.available(root) else { throw StorageError.offline }
        let cache = try inspect(id)
        let folder = directory(id)
        for asset in catalog.assets[id, default: []] {
            try Self.verify(folder.appendingPathComponent(asset.file.name), against: asset.file)
        }
        if let cache { try Self.verifyTokenizer(cache) }
        return folder
    }

    public func verifiedGigaAMFile(_ id: ModelID = .gigaam) throws -> URL {
        guard id.gigaAMVariant != nil, let asset = catalog.assets[id]?.first else { throw StorageError.catalog }
        return try verifiedDirectory(id).appendingPathComponent(asset.file.name)
    }

    private static func verifyTokenizer(_ url: URL) throws {
        let digest = try tokenizerDigest(Data(contentsOf: url))
        guard digest == "beb066da1eaf463cef410d6e66aff5037298851c86fa6bae41ac3c6fee01e7e7" else {
            throw StorageError.checksum("tokenizer.json")
        }
    }

    static func tokenizerDigest(_ data: Data) throws -> String {
        // The pinned loader writes the vocabulary verbatim. Only added token keys vary in order.
        guard let start = data.range(of: Data("  \"added_tokens\": ".utf8))?.upperBound,
            let end = data[start...].range(of: Data(",\n".utf8))?.lowerBound,
            let tokens = try? JSONSerialization.jsonObject(with: data[start..<end]) as? [[String: Any]]
        else { throw StorageError.invalidModel }
        let normalized = try JSONSerialization.data(
            withJSONObject: tokens, options: [.sortedKeys, .withoutEscapingSlashes])
        var hasher = SHA256()
        hasher.update(data: data[..<start])
        hasher.update(data: normalized)
        hasher.update(data: data[end...])
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    static func verify(_ url: URL, against file: ModelCatalog.File) throws {
        let handle = try FileHandle(forReadingFrom: url)
        var hasher = SHA256()
        var bytes: Int64 = 0
        while let data = try handle.read(upToCount: 4 * 1024 * 1024), !data.isEmpty {
            try Task.checkCancellation()
            bytes += Int64(data.count)
            hasher.update(data: data)
        }
        try handle.close()
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard bytes == file.bytes && digest == file.sha256 else { throw StorageError.checksum(file.name) }
    }
}

public actor ModelManager {
    public nonisolated let store: ModelStore
    private var active = Set<ModelID>()

    public init(store: ModelStore) {
        self.store = store
    }

    public func install(_ id: ModelID, progress: @escaping ModelProgress = { _ in }) async throws {
        try Task.checkCancellation()
        guard active.insert(id).inserted else { throw StorageError.conflict }
        defer { active.remove(id) }
        let fileManager = FileManager.default
        let root = store.root
        guard ModelLocation.available(root) else { throw StorageError.offline }
        let destination = store.directory(id)
        if fileManager.fileExists(atPath: destination.path) {
            _ = try store.verifiedDirectory(id)
            progress(1)
            return
        }
        let total = Double(store.catalog.bytes(id))
        let staging = root.appendingPathComponent(".download-\(UUID().uuidString)")
        try fileManager.createDirectory(
            at: staging, withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        do {
            var downloaded: Int64 = 0
            for asset in store.catalog.assets[id, default: []] {
                try Task.checkCancellation()
                let offset = downloaded
                let delegate = DownloadProgress { bytes in
                    progress(min(0.999, Double(offset + bytes) / total))
                }
                let (temporary, response) = try await session.download(from: asset.url, delegate: delegate)
                guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.scheme == "https"
                else { throw StorageError.transfer }
                let local = staging.appendingPathComponent(asset.file.name)
                try fileManager.moveItem(at: temporary, to: local)
                try ModelStore.verify(local, against: asset.file)
                downloaded += asset.file.bytes
                progress(min(0.999, Double(downloaded) / total))
            }
            try Task.checkCancellation()
            try fileManager.moveItem(at: staging, to: destination)
            progress(1)
        } catch {
            if fileManager.fileExists(atPath: staging.path) { try fileManager.removeItem(at: staging) }
            throw error
        }
    }

    public func remove(_ id: ModelID) throws {
        guard !active.contains(id) else { throw StorageError.conflict }
        guard ModelLocation.available(store.root) else { throw StorageError.offline }
        let folder = store.directory(id)
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink == false else {
            throw StorageError.invalidModel
        }
        try FileManager.default.trashItem(at: folder, resultingItemURL: nil)
    }
}
