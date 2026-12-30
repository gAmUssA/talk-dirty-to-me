import CryptoKit
import Darwin
import Foundation

struct DownloadDirectory: Sendable {
    let url: URL
    private let directory: FileHandle
    private let device: dev_t
    let number: ino_t
    private var descriptor: Int32 { directory.fileDescriptor }

    init(_ url: URL, exclusive: Bool = false) throws {
        let opened = open(url.path, O_RDONLY | O_CLOEXEC | O_DIRECTORY | O_NOFOLLOW)
        guard opened >= 0 else { throw Self.failure() }
        let handle = FileHandle(fileDescriptor: opened, closeOnDealloc: true)
        if exclusive, flock(opened, LOCK_EX | LOCK_NB) != 0 { throw Self.failure() }
        var info = stat()
        guard fstat(opened, &info) == 0 else { throw Self.failure() }
        self.url = url
        directory = handle
        device = info.st_dev
        number = info.st_ino
    }

    private static func failure(_ code: Int32 = errno) -> any Error {
        switch code {
        case EWOULDBLOCK, EEXIST, ENOTEMPTY: StorageError.conflict
        case ENOENT, ENXIO, ENODEV, ESTALE: StorageError.offline
        case ELOOP, ENOTDIR: StorageError.invalidPartial
        case EACCES, EPERM, EROFS: StorageError.noAccess
        default: NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }
    }

    func requireCurrent() throws {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_dev == device, info.st_ino == number else {
            throw StorageError.offline
        }
    }

    func locationKey() throws -> String {
        let fresh = URL(fileURLWithPath: url.path, isDirectory: true)
        guard let volume = try fresh.resourceValues(forKeys: [.volumeUUIDStringKey]).volumeUUIDString,
            !volume.isEmpty
        else { throw StorageError.volume }
        try requireCurrent()
        return Self.digest("\(volume)/\(number)")
    }

    static func digest(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    func availableBytes() throws -> Int64 {
        var info = statfs()
        guard fstatfs(descriptor, &info) == 0 else { throw Self.failure() }
        let (bytes, overflow) = info.f_bavail.multipliedReportingOverflow(by: UInt64(info.f_bsize))
        return overflow ? .max : Int64(clamping: bytes)
    }

    func entries() throws -> [String] {
        try requireCurrent()
        let entries = try FileManager.default.contentsOfDirectory(atPath: url.path)
        try requireCurrent()
        return entries
    }

    func subdirectory(_ name: String, create: Bool) throws -> Self {
        try requireCurrent()
        if create, mkdirat(descriptor, name, 0o700) != 0, errno != EEXIST { throw Self.failure() }
        let folder = try Self(url.appendingPathComponent(name, isDirectory: true))
        guard folder.device == device else { throw StorageError.invalidPartial }
        try requireCurrent()
        return folder
    }

    private func validate(_ info: stat) throws {
        guard info.st_mode & S_IFMT == S_IFREG, info.st_nlink == 1, info.st_dev == device else {
            throw StorageError.invalidPartial
        }
    }

    func size(_ name: String) throws -> Int64 {
        var info = stat()
        guard fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 else { throw Self.failure() }
        try validate(info)
        return info.st_size
    }

    func file(_ name: String, size: Int64, readOnly: Bool = false) throws -> FileHandle {
        try requireCurrent()
        let access = readOnly ? O_RDONLY : O_RDWR | (size > 0 ? 0 : O_CREAT)
        let flags = access | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK
        let opened = openat(descriptor, name, flags, 0o600)
        guard opened >= 0 else { throw Self.failure() }
        let handle = FileHandle(fileDescriptor: opened, closeOnDealloc: true)
        var info = stat()
        guard fstat(opened, &info) == 0 else { throw Self.failure() }
        try validate(info)
        guard info.st_size == size else { throw StorageError.conflict }
        return handle
    }

    func removeFile(_ name: String) throws {
        try requireCurrent()
        _ = try size(name)
        guard unlinkat(descriptor, name, 0) == 0 else { throw Self.failure() }
    }

    func discard(_ child: Self) throws {
        try requireCurrent()
        let names = try child.entries()
        for name in names { _ = try child.size(name) }
        for name in names { try child.removeFile(name) }
        try child.requireCurrent()
        guard unlinkat(descriptor, child.url.lastPathComponent, AT_REMOVEDIR) == 0 else { throw Self.failure() }
    }

    func publish(_ child: Self, as target: String) throws {
        try requireCurrent()
        try child.requireCurrent()
        let result = renameatx_np(
            descriptor, child.url.lastPathComponent, descriptor, target, UInt32(RENAME_EXCL))
        guard result == 0 else { throw Self.failure() }
    }
}
