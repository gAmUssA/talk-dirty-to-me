import CryptoKit
import Darwin
import Foundation

public actor HistoryStore {
    public enum Change: Sendable {
        case load
        case enable(HistoryRetention)
        case edit(HistoryArchive.Edit)
        case disable
    }

    private let directory: URL
    private let keys: any HistoryKeys
    private var archive: URL { directory.appending(path: "archive") }
    private var key: SymmetricKey?
    private var lock: FileHandle?

    public init(
        directory: URL = URL.applicationSupportDirectory.appending(path: "Talk Dirty to Me/History"),
        keys: any HistoryKeys = HistoryKeychain()
    ) {
        self.directory = directory
        self.keys = keys
    }

    public func apply(_ change: Change, at now: Date) throws(HistoryFailure) -> HistoryArchive? {
        do {
            switch change {
            case .load:
                key = nil
                guard try exists(archive) else {
                    try release()
                    return nil
                }
                try acquire()
                key = try keys.key(create: false)
                return try edit(.expire, at: now)
            case .enable(let period):
                try acquire()
                guard try !exists(archive) else { throw HistoryFailure.inUse }
                key = try keys.key(create: true)
                let empty = HistoryArchive(retention: period)
                try save(empty)
                return empty
            case .edit(let action):
                return try edit(action, at: now)
            case .disable:
                try disable()
                return nil
            }
        } catch let failure as HistoryFailure {
            throw failure
        } catch is CryptoKitError, is DecodingError {
            throw .unreadable
        } catch {
            throw .storage
        }
    }

    public func close() throws {
        key = nil
        try release()
    }

    private func disable() throws {
        try acquire()
        if try exists(archive, forRemoval: true) { try FileManager.default.removeItem(at: archive) }
        key = nil
        do { try keys.remove() } catch {
            throw HistoryFailure.keyRemoval
        }
        try release()
    }

    private func edit(_ action: HistoryArchive.Edit, at now: Date) throws -> HistoryArchive {
        guard let key, lock != nil, try exists(archive) else { throw HistoryFailure.unreadable }
        let data = try Data(contentsOf: archive)
        let box = try AES.GCM.SealedBox(combined: data)
        let plaintext = try AES.GCM.open(box, using: key)
        let previous = try PropertyListDecoder().decode(HistoryArchive.self, from: plaintext)
        try previous.validate()
        var next = previous
        try next.apply(action, at: now)
        if next != previous { try save(next) }
        return next
    }

    private func save(_ record: HistoryArchive) throws {
        guard let key, lock != nil else { throw HistoryFailure.key }
        try record.validate()
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let box = try AES.GCM.seal(encoder.encode(record), using: key)
        guard let ciphertext = box.combined else { throw HistoryFailure.storage }
        try ciphertext.write(to: archive, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: archive.path)
    }

    private func exists(_ url: URL, forRemoval: Bool = false) throws -> Bool {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            guard attributes[.type] as? FileAttributeType == .typeRegular,
                let size = attributes[.size] as? Int, forRemoval || size <= 4 * 1_024 * 1_024
            else { throw HistoryFailure.unreadable }
            return true
        } catch CocoaError.fileReadNoSuchFile {
            return false
        }
    }

    private func acquire() throws {
        guard lock == nil else { return }
        let files = FileManager.default
        try files.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let attributes = try files.attributesOfItem(atPath: directory.path)
        guard attributes[.type] as? FileAttributeType == .typeDirectory,
            attributes[.ownerAccountID] as? Int == Int(getuid())
        else { throw HistoryFailure.storage }
        try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
        var url = directory
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        try url.setResourceValues(flags)
        // Avoid lost deletions when a preview and a local build run at the same time.
        let path = directory.appending(path: "writer.lock").path
        let descriptor = open(path, O_RDWR | O_CREAT | O_EXLOCK | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else {
            throw errno == EWOULDBLOCK ? HistoryFailure.inUse : HistoryFailure.storage
        }
        lock = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
    }

    private func release() throws {
        try lock?.close()
        lock = nil
    }
}
