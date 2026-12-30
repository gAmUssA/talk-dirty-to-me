import CryptoKit
import Foundation

public typealias ModelProgress = @Sendable (_ fraction: Double) -> Void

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
        try verify(handle, against: file)
        try handle.close()
    }

    static func verify(
        _ handle: FileHandle, against file: ModelCatalog.File, consume: (Data) -> Void = { _ in }
    ) throws {
        try handle.seek(toOffset: 0)
        var hasher = SHA256()
        var bytes: Int64 = 0
        while let data = try handle.read(upToCount: 4 * 1024 * 1024), !data.isEmpty {
            try Task.checkCancellation()
            bytes += Int64(data.count)
            guard bytes <= file.bytes else { throw StorageError.checksum(file.name) }
            hasher.update(data: data)
            consume(data)
        }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        guard bytes == file.bytes && digest == file.sha256 else { throw StorageError.checksum(file.name) }
    }
}

public actor ModelManager {
    public nonisolated let store: ModelStore
    private let transport: any ModelTransport
    private let freeSpace: @Sendable (DownloadDirectory) throws -> Int64
    private var active = Set<ModelID>()

    public init(store: ModelStore) {
        self.init(store: store, transport: HTTPSModelTransport())
    }

    init(
        store: ModelStore, transport: any ModelTransport,
        freeSpace: @escaping @Sendable (DownloadDirectory) throws -> Int64 = { try $0.availableBytes() }
    ) {
        self.store = store
        self.transport = transport
        self.freeSpace = freeSpace
    }

    public func install(
        _ id: ModelID, resuming partial: PartialDownload? = nil, progress: @escaping ModelProgress = { _ in }
    ) async throws {
        try await install(id, resuming: partial, verifying: {}, progress: progress)
    }

    public func install(
        _ id: ModelID, resuming partial: PartialDownload? = nil,
        verifying: @Sendable () -> Void, progress: @escaping ModelProgress
    ) async throws {
        try Task.checkCancellation()
        guard active.insert(id).inserted else { throw StorageError.conflict }
        defer { active.remove(id) }
        let root = try DownloadDirectory(store.root, exclusive: true)
        if FileManager.default.fileExists(atPath: store.directory(id).path) {
            guard partial == nil else { throw StorageError.conflict }
            verifying()
            _ = try store.verifiedDirectory(id)
            progress(1)
            return
        }
        let assets = store.catalog.assets[id, default: []]
        let name = try PartialDownload.name(id, location: root.locationKey(), assets: assets)
        if let partial, partial.id != name { throw StorageError.offline }
        let exists = try root.entries().contains(name)
        guard partial == nil || exists else { throw StorageError.offline }
        let total = store.catalog.bytes(id)
        if !exists { try requireSpace(total, in: root) }
        try Task.checkCancellation()
        let folder = try root.subdirectory(name, create: !exists)
        if let partial, partial.number != folder.number { throw StorageError.conflict }
        let sizes = try PartialDownload.sizes(in: folder, files: assets.map(\.file))
        let saved = sizes.values.reduce(0, +)
        try requireSpace(total - saved, in: root)
        var done: Int64 = saved
        progress(min(0.999, Double(done) / Double(total)))
        for asset in assets {
            try Task.checkCancellation()
            let offset = sizes[asset.file.name, default: 0]
            let base = done - offset
            try await receive(asset, into: folder, offset: offset) { bytes in
                progress(min(0.999, Double(base + bytes) / Double(total)))
            }
            done = base + asset.file.bytes
            progress(min(0.999, Double(done) / Double(total)))
        }
        try Task.checkCancellation()
        let final = try PartialDownload.sizes(in: folder, files: assets.map(\.file))
        guard final.values.reduce(0, +) == total else { throw StorageError.invalidPartial }
        verifying()
        for asset in assets {
            try Task.checkCancellation()
            try verify(asset.file, in: folder)
        }
        try Task.checkCancellation()
        try root.publish(folder, as: store.catalog.folder(id))
        progress(1)
    }

    private func requireSpace(_ bytes: Int64, in root: DownloadDirectory) throws {
        let available = try freeSpace(root)
        if available < bytes { throw StorageError.space(bytes - available) }
    }

    private func receive(
        _ asset: ModelCatalog.Asset, into folder: DownloadDirectory, offset: Int64,
        report: @escaping @Sendable (Int64) -> Void
    ) async throws {
        guard offset < asset.file.bytes else { return }
        let handle = try folder.file(asset.file.name, size: offset)
        let transfer = ModelTransfer(asset: asset, handle: handle, offset: offset, report: report)
        do {
            try await transport.fetch(transfer)
        } catch let error as URLError where error.code == .cancelled && Task.isCancelled {
            throw CancellationError()
        }
        try transfer.finish()
        try handle.close()
    }

    private func verify(_ file: ModelCatalog.File, in folder: DownloadDirectory) throws {
        let handle = try folder.file(file.name, size: file.bytes)
        do {
            try ModelStore.verify(handle, against: file)
        } catch StorageError.checksum {
            try handle.close()
            try folder.removeFile(file.name)
            throw StorageError.corruptDownload(file.name)
        }
        try handle.close()
    }

    public func discard(_ download: PartialDownload) throws {
        guard !active.contains(download.model) else { throw StorageError.conflict }
        let root = try DownloadDirectory(store.root, exclusive: true)
        let inventory = try store.partialDownloads { _, id in
            if id == download.id { throw StorageError.invalidPartial }
        }
        guard inventory.contains(download) else { throw StorageError.conflict }
        let folder = try root.subdirectory(download.id, create: false)
        guard folder.number == download.number else { throw StorageError.conflict }
        try root.discard(folder)
    }

    public func remove(_ id: ModelID) throws {
        guard !active.contains(id) else { throw StorageError.conflict }
        let root = try DownloadDirectory(store.root, exclusive: true)
        defer { withExtendedLifetime(root) {} }
        let folder = store.directory(id)
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink == false else {
            throw StorageError.invalidModel
        }
        try FileManager.default.trashItem(at: folder, resultingItemURL: nil)
    }
}
