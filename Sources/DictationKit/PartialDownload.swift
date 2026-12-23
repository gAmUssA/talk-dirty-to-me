import Foundation

public struct PartialDownload: Sendable, Identifiable, Equatable {
    public let id: String
    public let model: ModelID
    public let bytes: Int64
    public let current: Bool
    let number: UInt64

    static func prefix(_ model: ModelID, location: String) -> String {
        ".tdtm-partial-schema_version-1-\(model.rawValue)-\(location)-"
    }

    static func name(_ model: ModelID, location: String, assets: [ModelCatalog.Asset]) -> String {
        let manifest = assets.map { "\($0.url.absoluteString) \($0.file.bytes) \($0.file.sha256)" }
        return prefix(model, location: location) + DownloadDirectory.digest(manifest.joined(separator: "\n"))
    }

    static func sizes(
        in folder: DownloadDirectory, files: [ModelCatalog.File]?
    ) throws -> [String: Int64] {
        let allowed = files.map { Dictionary(uniqueKeysWithValues: $0.map { ($0.name, $0.bytes) }) }
        var sizes = [String: Int64]()
        for name in try folder.entries() {
            guard name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9_.-]*/) != nil else {
                throw StorageError.invalidPartial
            }
            let size = try folder.size(name)
            if let allowed {
                guard let expected = allowed[name], size <= expected else { throw StorageError.invalidPartial }
            }
            sizes[name] = size
        }
        return sizes
    }
}

extension ModelStore {
    public func partialDownloads(
        onInvalid: (ModelID, String) throws -> Void = { _, _ in throw StorageError.invalidPartial }
    ) throws -> [PartialDownload] {
        let directory = try DownloadDirectory(root)
        let names = try directory.entries().filter { $0.hasPrefix(".tdtm-partial-schema_version-1-") }
        guard !names.isEmpty else { return [] }
        let location = try directory.locationKey()
        var items = [PartialDownload]()
        for model in ModelID.allCases {
            let prefix = PartialDownload.prefix(model, location: location)
            let assets = catalog.assets[model, default: []]
            for name in names where name.hasPrefix(prefix) {
                guard name.dropFirst(prefix.count).wholeMatch(of: /[a-f0-9]{64}/) != nil else { continue }
                let current = name == PartialDownload.name(model, location: location, assets: assets)
                do {
                    let folder = try directory.subdirectory(name, create: false)
                    let sizes = try PartialDownload.sizes(in: folder, files: current ? assets.map(\.file) : nil)
                    items.append(
                        .init(
                            id: name, model: model, bytes: sizes.values.reduce(0, +),
                            current: current, number: folder.number))
                } catch StorageError.invalidPartial {
                    try onInvalid(model, name)
                }
            }
        }
        try directory.requireCurrent()
        return items.sorted { $0.id < $1.id }
    }
}
