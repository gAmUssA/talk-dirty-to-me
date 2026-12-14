import Foundation

private struct LocationRecord: Codable {
    enum CodingKeys: String, CodingKey {
        case version, path
        case schemaVersion = "schema_version"
    }
    let version: Int
    let schemaVersion: Int?
    let path: String
}

public struct ModelLocation: Sendable {

    private let base: URL
    private var recordURL: URL { base.appendingPathComponent("storage.json") }

    public init(base: URL = URL.applicationSupportDirectory.appendingPathComponent("Talk Dirty to Me")) {
        self.base = base
    }

    public func load() throws -> URL {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: recordURL.path) {
            let local = base.appendingPathComponent("Models")
            try fileManager.createDirectory(at: local, withIntermediateDirectories: true)
            return local
        }
        let record = try JSONDecoder().decode(LocationRecord.self, from: Data(contentsOf: recordURL))
        guard record.version == 1, record.schemaVersion == nil || record.schemaVersion == 2,
            record.path.hasPrefix("/"), record.path != "/", !record.path.utf8.contains(0),
            URL(fileURLWithPath: record.path, isDirectory: true).standardizedFileURL.path == record.path
        else {
            throw StorageError.location
        }
        if record.schemaVersion == nil { try persist(record.path) }
        return URL(fileURLWithPath: record.path, isDirectory: true)
    }

    @discardableResult
    public func select(_ folder: URL) throws -> URL {
        let fileManager = FileManager.default
        let folder = folder.standardizedFileURL.resolvingSymlinksInPath()
        guard folder.isFileURL, folder.path != "/", Self.available(folder),
            fileManager.isWritableFile(atPath: folder.path)
        else { throw StorageError.offline }
        try persist(folder.path)
        return folder
    }

    private func persist(_ path: String) throws {
        let record = LocationRecord(version: 1, schemaVersion: 2, path: path)
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try JSONEncoder().encode(record).write(to: recordURL, options: .atomic)
    }

    public static func available(_ folder: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory)
            && isDirectory.boolValue
    }
}
