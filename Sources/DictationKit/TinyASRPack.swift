import Foundation
import zlib

enum TinyASRAsset: String, CaseIterable {
    case speech = "en-ru-uk.tzf.gz"
    case voice = "silero_vad.onnx.gz"
    case language = "tinylid.bin.gz"

    var expandedBytes: Int {
        switch self {
        case .speech: 38_257_705
        case .voice: 2_204_103
        case .language: 4_443_098
        }
    }
}

public struct TinyASRPack: Sendable {
    public let speech: Data
    public let voice: Data
    public let language: Data

    static func expand(_ archive: inout Data, bytes: Int) throws -> Data {
        try Task.checkCancellation()
        guard !archive.isEmpty, bytes > 0, bytes <= TinyASRAsset.speech.expandedBytes,
            let inputSize = UInt32(exactly: archive.count)
        else { throw StorageError.invalidModel }
        var stream = z_stream()
        let size = Int32(MemoryLayout<z_stream>.size)
        guard inflateInit2_(&stream, MAX_WBITS + 16, ZLIB_VERSION, size) == Z_OK else {
            throw StorageError.invalidModel
        }
        var output = Data(count: bytes)
        let status = archive.withUnsafeMutableBytes { input in
            output.withUnsafeMutableBytes { destination in
                stream.next_in = input.bindMemory(to: Bytef.self).baseAddress
                stream.avail_in = inputSize
                stream.next_out = destination.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = UInt32(bytes)
                return inflate(&stream, Z_FINISH)
            }
        }
        let closed = inflateEnd(&stream)
        guard status == Z_STREAM_END, closed == Z_OK, stream.avail_in == 0, stream.avail_out == 0 else {
            throw StorageError.invalidModel
        }
        try Task.checkCancellation()
        return output
    }
}

extension ModelStore {
    public func verifiedTinyASRPack() throws -> TinyASRPack {
        try Task.checkCancellation()
        try requireInstalled(.tinyASR)
        do {
            let folder = try DownloadDirectory(directory(.tinyASR))
            func load(_ asset: TinyASRAsset) throws -> Data {
                guard let file = catalog.assets[.tinyASR]?.first(where: { $0.file.name == asset.rawValue })?.file,
                    file.bytes <= asset.expandedBytes
                else { throw StorageError.catalog }
                let handle = try folder.file(file.name, size: file.bytes, readOnly: true)
                var archive = Data()
                archive.reserveCapacity(Int(file.bytes))
                // Inflate the same bytes we hashed, even if the file changes or the drive disconnects.
                try Self.verify(handle, against: file) { archive.append($0) }
                try handle.close()
                return try TinyASRPack.expand(&archive, bytes: asset.expandedBytes)
            }
            return try TinyASRPack(speech: load(.speech), voice: load(.voice), language: load(.language))
        } catch StorageError.invalidPartial {
            throw StorageError.invalidModel
        }
    }
}
