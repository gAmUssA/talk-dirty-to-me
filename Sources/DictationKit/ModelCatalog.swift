import CryptoKit
import Foundation

public enum GigaAMVariant: String, Sendable {
    case multilingualV2 = "gigaam-multilingual-v2-e2e-rnnt"
    case bilingualV4 = "gigaam-v4-e2e-rnnt"
}

public enum ModelID: String, CaseIterable, Codable, Sendable, Identifiable {
    case gigaam
    case tinyASR = "tinyasr"
    case gigaamDev = "gigaam-dev"
    case gigaamDev10K = "gigaam-dev-10k"
    case qwen17, qwen06, parakeet, whisper, cleanup
    public var id: String { rawValue }
    public var gigaAMVariant: GigaAMVariant? {
        switch self {
        case .gigaam: .multilingualV2
        case .gigaamDev, .gigaamDev10K: .bilingualV4
        default: nil
        }
    }
    public var name: String {
        switch self {
        case .gigaam: "GigaAM Multilingual v2"
        case .tinyASR: "TinyASR"
        case .gigaamDev: "GigaAM-Dev"
        case .gigaamDev10K: "GigaAM-Dev 10K (Experimental)"
        case .qwen17: "Qwen3-ASR 1.7B"
        case .qwen06: "Qwen3-ASR 0.6B"
        case .parakeet: "Parakeet TDT v3"
        case .whisper: "Whisper Large v3 Turbo"
        case .cleanup: "Qwen3 1.7B"
        }
    }
}

public enum StorageError: LocalizedError, Equatable {
    case catalog, location, offline, conflict, transfer
    case invalidPartial, volume
    case space(Int64)
    case corruptDownload(String)
    case checksum(String)
    case missing(ModelID)
    case invalidModel, noAccess
    public var errorDescription: String? {
        switch self {
        case .catalog: "The bundled model list is invalid. Reinstall the application."
        case .location: "The saved model location is invalid. Select a folder in Storage."
        case .offline: "Model storage is unavailable. Connect the drive or choose another folder."
        case .noAccess: "Select your model folder in Storage to allow access."
        case .conflict: "This model is already being installed. Wait for it to finish."
        case .transfer: "The model server did not return a file. Check your connection and try again."
        case .invalidPartial:
            "Check the unfinished files in your model folder. The download couldn’t resume safely."
        case .volume: "Choose a model folder on a drive that provides a volume ID."
        case .space(let bytes):
            "Free \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) more on the model drive."
        case .corruptDownload(let file):
            "\(file) failed verification. Retry the download to replace that file."
        case .checksum(let name): "\(name) failed verification. Remove this model and download it again."
        case .missing(let id): "Download \(id.name) in Storage before dictating."
        case .invalidModel:
            "The model folder is incomplete or contains unexpected weights. Reinstall the model."
        }
    }
}

public struct ModelCatalog: Sendable {
    struct File: Decodable, Sendable {
        let name: String
        let bytes: Int64
        let sha256: String
    }

    struct Source: Decodable, Sendable {
        let engine: ModelID
        let repository: String
        let revision: String
        let files: [File]
    }

    private struct Manifest: Decodable {
        let version: Int
        let sources: [Source]
    }

    struct Asset: Sendable {
        let url: URL
        let file: File
    }

    let assets: [ModelID: [Asset]]
    private let directories: [ModelID: String]

    public init() throws {
        guard let url = Bundle.module.url(forResource: "Models", withExtension: "json") else {
            throw StorageError.catalog
        }
        try self.init(data: Data(contentsOf: url))
    }

    init(data: Data) throws {
        let manifest = try JSONDecoder().decode(Manifest.self, from: data)
        guard manifest.version == 1 else { throw StorageError.catalog }
        var assets = [ModelID: [Asset]]()
        var directories = [ModelID: String]()
        for source in manifest.sources {
            let model = source.engine
            if model == .tinyASR, directories[model] != nil { throw StorageError.catalog }
            guard source.repository.wholeMatch(of: /[A-Za-z0-9_-]+\/[A-Za-z0-9_-][A-Za-z0-9_.-]*/) != nil,
                source.revision.wholeMatch(of: /[a-f0-9]{40}/) != nil,
                !source.files.isEmpty
            else { throw StorageError.catalog }
            directories[model, default: model.rawValue] += "-" + source.revision.prefix(12)
            let root = "https://huggingface.co/\(source.repository)/resolve/\(source.revision)/"
            let prefix = model == .tinyASR ? root + "models/" : root
            for file in source.files {
                guard file.name.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9_.-]*/) != nil,
                    file.bytes > 0, file.bytes < 8_000_000_000,
                    file.sha256.wholeMatch(of: /[a-f0-9]{64}/) != nil,
                    !(assets[model] ?? []).contains(where: {
                        $0.file.name.lowercased() == file.name.lowercased()
                    }),
                    let url = URL(string: prefix + file.name)
                else { throw StorageError.catalog }
                assets[model, default: []].append(Asset(url: url, file: file))
            }
        }
        for id in ModelID.allCases {
            try Self.validate(Set(assets[id, default: []].map(\.file.name)), for: id)
        }
        self.assets = assets
        self.directories = directories
    }

    private static func validate(_ names: Set<String>, for id: ModelID) throws {
        if id == .tinyASR {
            guard names == Set(TinyASRAsset.allCases.map(\.rawValue)) else { throw StorageError.catalog }
        } else if id.gigaAMVariant != nil {
            guard names.count == 1, names.first?.hasSuffix(".gguf") == true else {
                throw StorageError.catalog
            }
        } else {
            guard names.contains("config.json"), names.contains(where: { $0.hasSuffix(".safetensors") }),
                !names.contains(where: { $0.hasSuffix(".gguf") }),
                id != .whisper || names.contains("tokenizer.json")
            else { throw StorageError.catalog }
        }
    }

    public func bytes(_ id: ModelID) -> Int64 {
        assets[id, default: []].reduce(0) { $0 + $1.file.bytes }
    }

    func folder(_ id: ModelID) -> String {
        directories[id, default: id.rawValue]
    }
}
