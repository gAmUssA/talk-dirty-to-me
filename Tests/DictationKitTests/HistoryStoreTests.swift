import CryptoKit
import Foundation
import Security
import Synchronization
import Testing

@testable import DictationKit

private let instant = Date(timeIntervalSince1970: 1_666_666_000)

private final class TestKeys: HistoryKeys {
    let reads = Mutex<[Bool]>([])
    let removals = Mutex(0)
    let unavailable = Mutex(false)
    let secret: SymmetricKey

    init(byte: UInt8 = 9) {
        secret = SymmetricKey(data: Data(repeating: byte, count: 32))
    }

    func key(create: Bool) throws(HistoryFailure) -> SymmetricKey {
        reads.withLock { $0.append(create) }
        guard !unavailable.withLock({ $0 }) else { throw .key }
        return secret
    }

    func remove() throws(HistoryFailure) {
        removals.withLock { $0 += 1 }
    }
}

private struct HistoryFixture {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let keys = TestKeys()
    var file: URL { folder.appending(path: "archive") }
    var store: HistoryStore { HistoryStore(directory: folder, keys: keys) }

    func cleanup() {
        if FileManager.default.fileExists(atPath: folder.path) {
            do { try FileManager.default.removeItem(at: folder) } catch { Issue.record(error) }
        }
    }

    func save(_ store: HistoryStore) async throws -> HistoryArchive {
        let id = try #require(UUID(uuidString: "1794DD37-5F1B-456A-AB85-616EB809B18D"))
        let add = HistoryArchive.Edit.save(id: id, createdAt: instant, text: "Test private phrase. Проверь Swift.")
        let saved = try await store.apply(.edit(add), at: instant)
        return try #require(saved)
    }
}

@Test func historyStaysOffWithoutTouchingAKeyOrCreatingFiles() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let store = test.store
    let state = try await store.apply(.load, at: instant)
    #expect(state == nil)
    await #expect(throws: HistoryFailure.unreadable) {
        try await store.apply(.edit(.clear), at: instant)
    }
    #expect(test.keys.reads.withLock { $0.isEmpty })
    #expect(!FileManager.default.fileExists(atPath: test.folder.path))
}

@Test func onlyEncryptedTextSurvivesRestartAndExpiryWhilePaused() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let store = test.store
    let empty = try await store.apply(.enable(.hour), at: instant)
    #expect(empty?.entries.isEmpty == true)
    let saved = try await test.save(store)
    #expect(saved.matching("swift", at: instant).count == 1)
    let paused = try await store.apply(.edit(.pause(true)), at: instant)
    #expect(paused?.paused == true)
    let bytes = try Data(contentsOf: test.file)
    #expect(bytes.range(of: Data("Test private phrase".utf8)) == nil)
    for encoding in [String.Encoding.utf16BigEndian, .utf16LittleEndian, .utf8] {
        let encoded = try #require("Проверь Swift".data(using: encoding))
        #expect(bytes.range(of: encoded) == nil)
    }
    let attributes = try FileManager.default.attributesOfItem(atPath: test.file.path)
    #expect(attributes[.posixPermissions] as? Int == 0o600)
    let directory = try FileManager.default.attributesOfItem(atPath: test.folder.path)
    #expect(directory[.posixPermissions] as? Int == 0o700)
    #expect(try test.folder.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)
    try await store.close()

    let restart = test.store
    let restored = try await restart.apply(.load, at: instant.addingTimeInterval(3_599))
    #expect(restored == paused)
    let expired = try await restart.apply(.edit(.expire), at: instant.addingTimeInterval(3_600))
    #expect(expired?.paused == true)
    #expect(expired?.entries.isEmpty == true)
    try await restart.close()
    let reopened = test.store
    let purged = try await reopened.apply(.load, at: instant)
    #expect(purged?.entries.isEmpty == true)
    #expect(test.keys.reads.withLock { $0 } == [true, false, false])
    try await reopened.close()
}

@Test func duplicateWritersCannotResurrectDeletedOrClearedHistory() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let first = test.store
    _ = try await first.apply(.enable(.day), at: instant)
    let saved = try await test.save(first)
    let entry = try #require(saved.entries.first)
    let second = test.store
    for change in [HistoryStore.Change.load, .enable(.week), .disable] {
        await #expect(throws: HistoryFailure.inUse) { try await second.apply(change, at: instant) }
    }
    _ = try await first.apply(.edit(.delete(entry.id)), at: instant)
    try await first.close()
    let deleted = try await second.apply(.load, at: instant)
    #expect(deleted?.entries.isEmpty == true)
    _ = try await test.save(second)
    _ = try await second.apply(.edit(.clear), at: instant)
    try await second.close()
    let cleared = try await first.apply(.load, at: instant)
    #expect(cleared == deleted)
    _ = try await test.save(first)
    let off = try await first.apply(.disable, at: instant)
    #expect(off == nil)
    #expect(test.keys.removals.withLock { $0 } == 1)
    #expect(!FileManager.default.fileExists(atPath: test.file.path))
    let after = try await second.apply(.load, at: instant)
    #expect(after == nil)
}

@Test func lockedMissingOrWrongKeysDoNotReplaceHistory() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let store = test.store
    _ = try await store.apply(.enable(.hour), at: instant)
    let expected = try await test.save(store)
    let bytes = try Data(contentsOf: test.file)
    try await store.close()
    test.keys.unavailable.withLock { $0 = true }
    await #expect(throws: HistoryFailure.key) { try await store.apply(.load, at: instant) }
    #expect(try Data(contentsOf: test.file) == bytes)
    test.keys.unavailable.withLock { $0 = false }
    let opened = try await store.apply(.load, at: instant)
    #expect(opened == expected)
    try await store.close()
    let wrong = HistoryStore(directory: test.folder, keys: TestKeys(byte: 2))
    await #expect(throws: HistoryFailure.unreadable) { try await wrong.apply(.load, at: instant) }
    await #expect(throws: HistoryFailure.unreadable) { try await wrong.apply(.edit(.clear), at: instant) }
    #expect(try Data(contentsOf: test.file) == bytes)
    try await wrong.close()
}

@Test func unknownOrMalformedHistoryIsPreservedUntilExplicitErasure() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let store = test.store
    _ = try await store.apply(.enable(.day), at: instant)
    let saved = try await test.save(store)
    let valid = try PropertyListEncoder().encode(saved)
    let decoded = try PropertyListSerialization.propertyList(from: valid, format: nil)
    let original = try #require(decoded as? [String: Any])
    let entries = try #require(original["entries"] as? [[String: Any]])
    let entry = try #require(entries.first)
    let older = entry.merging([
        "id": "2794DD37-5F1B-456A-AB85-616EB809B18D",
        "createdAt": instant.addingTimeInterval(-10), "expiresAt": instant.addingTimeInterval(60)
    ]) { $1 }
    let invalid: [([String: Any], HistoryFailure)] = [
        (["schema_version": 2], .version), (["retention": "forever"], .unreadable),
        (["entries": [entry, entry]], .unreadable),
        (["entries": [older, entry]], .unreadable),
        (["entries": [entry.merging(["schema_version": 2]) { $1 }]], .version),
        (["entries": [entry.merging(["text": ""]) { $1 }]], .unreadable),
        (["entries": [entry.merging(["expiresAt": instant]) { $1 }]], .unreadable)
    ]
    for (change, failure) in invalid {
        let document = original.merging(change) { $1 }
        let binary = try PropertyListSerialization.data(fromPropertyList: document, format: .binary, options: 0)
        let sealed = try AES.GCM.seal(binary, using: test.keys.secret)
        let data = try #require(sealed.combined)
        try data.write(to: test.file)
        await #expect(throws: failure) { try await store.apply(.load, at: instant) }
        #expect(try Data(contentsOf: test.file) == data)
    }
    let damaged = Data("incomplete".utf8)
    try damaged.write(to: test.file)
    await #expect(throws: HistoryFailure.unreadable) { try await store.apply(.load, at: instant) }
    #expect(try Data(contentsOf: test.file) == damaged)
    _ = try await store.apply(.disable, at: instant)
    #expect(!FileManager.default.fileExists(atPath: test.file.path))
}

@Test func historyRejectsSymlinkedFilesAndUnsafeDirectories() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    try Data("unrelated".utf8).write(to: test.folder)
    let store = test.store
    await #expect(throws: HistoryFailure.storage) { try await store.apply(.enable(.day), at: instant) }
    #expect(try Data(contentsOf: test.folder) == Data("unrelated".utf8))
    try FileManager.default.removeItem(at: test.folder)
    try FileManager.default.createDirectory(at: test.folder, withIntermediateDirectories: true)
    let other = test.folder.appending(path: "other")
    try Data("unrelated".utf8).write(to: other)
    try FileManager.default.createSymbolicLink(at: test.file, withDestinationURL: other)
    await #expect(throws: HistoryFailure.unreadable) { try await store.apply(.load, at: instant) }
    await #expect(throws: HistoryFailure.unreadable) { try await store.apply(.enable(.day), at: instant) }
    #expect(try Data(contentsOf: other) == Data("unrelated".utf8))
    try await store.close()
}

@Test func oversizedHistoryCanOnlyBeRemovedByAnExplicitReset() async throws {
    let test = HistoryFixture()
    defer { test.cleanup() }
    let store = test.store
    _ = try await store.apply(.enable(.day), at: instant)
    try Data(repeating: 7, count: 4_194_305).write(to: test.file)
    await #expect(throws: HistoryFailure.unreadable) { try await store.apply(.load, at: instant) }
    #expect(FileManager.default.fileExists(atPath: test.file.path))
    _ = try await store.apply(.disable, at: instant)
    #expect(!FileManager.default.fileExists(atPath: test.file.path))
}
