import Foundation

public enum HistoryRetention: String, CaseIterable, Codable, Sendable {
    case hour, day, week

    public var interval: TimeInterval {
        switch self {
        case .hour: 3_600
        case .day: 86_400
        case .week: 604_800
        }
    }
}

public enum HistoryFailure: LocalizedError, Equatable, Sendable {
    case unreadable, version, key, keyRemoval, storage, inUse, tooLong, expired

    public var errorDescription: String? {
        switch self {
        case .unreadable: "History couldn’t be opened. Retry with the original key or delete the archive."
        case .version: "This history needs a different version of the app. Update the app and try again."
        case .key: "History needs its local key. Unlock your login Keychain and try again."
        case .keyRemoval:
            "Saved phrases were deleted. Unlock your login Keychain and retry removing the local key."
        case .storage:
            "History couldn’t be updated. Check free space and access to Application Support, then retry."
        case .inUse: "Another copy of the app has History open. Quit that copy and try again."
        case .tooLong: "This phrase was too long to save. Use the text in your editor or clipboard."
        case .expired: "That phrase has expired. Choose a more recent one."
        }
    }
}

public struct HistoryEntry: Codable, Identifiable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case id, createdAt, expiresAt, text
    }

    static let maximumBytes = 16 * 1024
    let schemaVersion: Int
    public let id: UUID
    public let createdAt: Date
    public fileprivate(set) var expiresAt: Date
    public let text: String

    func validate(retention: HistoryRetention) throws(HistoryFailure) {
        guard schemaVersion == 1 else { throw .version }
        guard createdAt.timeIntervalSinceReferenceDate.isFinite, expiresAt > createdAt,
            expiresAt <= createdAt.addingTimeInterval(retention.interval),
            text.utf8.count <= Self.maximumBytes, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { throw .unreadable }
    }

    public func current(at now: Date) -> Bool { createdAt <= now && now < expiresAt }

    public func match(for query: String) -> Range<String.Index>? {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive])
    }
}

public struct HistoryArchive: Codable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case retention, paused, entries
    }

    static let maximumEntries = 100
    private let schemaVersion: Int
    public private(set) var retention: HistoryRetention
    public private(set) var paused: Bool
    public private(set) var entries: [HistoryEntry]

    init(retention: HistoryRetention) {
        schemaVersion = 1
        self.retention = retention
        paused = false
        entries = []
    }

    func validate() throws(HistoryFailure) {
        guard schemaVersion == 1 else { throw .version }
        guard entries.count <= Self.maximumEntries, Set(entries.map(\.id)).count == entries.count,
            zip(entries, entries.dropFirst()).allSatisfy({ $0.createdAt >= $1.createdAt })
        else { throw .unreadable }
        for entry in entries { try entry.validate(retention: retention) }
    }

    public func matching(_ query: String, at now: Date) -> [HistoryEntry] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { $0.current(at: now) && (needle.isEmpty || $0.match(for: needle) != nil) }
    }

    public enum Edit: Sendable {
        case pause(Bool)
        case retain(HistoryRetention)
        case save(id: UUID, createdAt: Date, text: String)
        case delete(UUID)
        case clear
        case expire
    }

    mutating func apply(_ edit: Edit, at now: Date) throws(HistoryFailure) {
        entries.removeAll { !$0.current(at: now) }
        switch edit {
        case .pause(let value): paused = value
        case .retain(let period):
            retention = period
            for index in entries.indices {
                let deadline = entries[index].createdAt.addingTimeInterval(period.interval)
                entries[index].expiresAt = min(deadline, entries[index].expiresAt)
            }
            entries.removeAll { !$0.current(at: now) }
        case .save(let id, let start, let text):
            try add(id: id, start: start, text: text, at: now)
        case .delete(let id): entries.removeAll { $0.id == id }
        case .clear: entries.removeAll()
        case .expire: break
        }
    }

    private mutating func add(id: UUID, start: Date, text: String, at now: Date) throws(HistoryFailure) {
        guard !paused, !entries.contains(where: { $0.id == id }),
            !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else { return }
        guard text.utf8.count <= HistoryEntry.maximumBytes else { throw .tooLong }
        let entry = HistoryEntry(
            schemaVersion: 1, id: id, createdAt: start, expiresAt: start.addingTimeInterval(retention.interval),
            text: text)
        guard entry.current(at: now) else { return }
        let index = entries.firstIndex { $0.createdAt <= start } ?? entries.endIndex
        entries.insert(entry, at: index)
        if entries.count > Self.maximumEntries { entries.removeLast() }
    }
}
