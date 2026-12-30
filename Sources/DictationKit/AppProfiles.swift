import Foundation

public struct AppProfiles: Codable, Equatable, Sendable {
    public static let limit = 32

    public struct Assignment: Codable, Equatable, Identifiable, Sendable {
        public let bundleID: String
        public let profile: String
        public var id: String { bundleID }
    }

    public enum Failure: LocalizedError {
        case invalidApp, missing, limit

        public var errorDescription: String? {
            switch self {
            case .invalidApp: "Choose a Mac app with a valid bundle identifier."
            case .missing: "This profile has changed. Choose a saved profile again."
            case .limit: "Assign up to \(AppProfiles.limit) apps. Remove one to make room."
            }
        }
    }

    public fileprivate(set) var enabled: Bool
    public let entries: [Assignment]

    fileprivate init(enabled: Bool, entries: [Assignment]) throws(Failure) {
        guard (1...Self.limit).contains(entries.count) else { throw .limit }
        var apps = Set<String>()
        for entry in entries {
            guard Self.valid(entry.bundleID), apps.insert(entry.bundleID.lowercased()).inserted else {
                throw .invalidApp
            }
        }
        self.enabled = enabled
        self.entries = entries
    }

    public init(from decoder: any Decoder) throws {
        let record = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            enabled: record.decode(Bool.self, forKey: .enabled),
            entries: record.decode([Assignment].self, forKey: .entries))
    }

    static func valid(_ identifier: String) -> Bool {
        identifier.utf8.count <= 255 && identifier.wholeMatch(of: /[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+/) != nil
    }

    func referencesOnly(_ profiles: DictationProfiles?) -> Bool {
        guard let profiles else { return false }
        let names = Set(profiles.entries.map(\.name))
        return entries.allSatisfy { names.contains($0.profile) }
    }
}

extension Preferences {
    public var usesAppProfiles: Bool {
        get { appProfiles?.enabled == true }
        set { appProfiles?.enabled = newValue }
    }

    var hasKeyboardAssignment: Bool {
        guard usesAppProfiles, let appProfiles, let profiles else { return false }
        return profiles.entries.contains { profile in
            profile.language == .keyboard && appProfiles.entries.contains { $0.profile == profile.name }
        }
    }

    public func profile(for bundleID: String?) -> DictationProfile? {
        guard usesAppProfiles, let bundleID,
            let name = appProfiles?.entries.first(where: { $0.bundleID == bundleID })?.profile
        else { return nil }
        return profiles?.entries.first { $0.name == name }
    }

    public mutating func assign(_ profile: DictationProfile?, to bundleID: String) throws(AppProfiles.Failure) {
        guard AppProfiles.valid(bundleID) else { throw .invalidApp }
        var entries = appProfiles?.entries ?? []
        let index = entries.firstIndex { $0.bundleID == bundleID }
        if let profile {
            guard profiles?.entries.contains(profile) == true else { throw .missing }
            let assignment = AppProfiles.Assignment(bundleID: bundleID, profile: profile.name)
            if let index {
                entries[index] = assignment
            } else {
                entries.append(assignment)
            }
        } else if let index {
            entries.remove(at: index)
        }
        appProfiles =
            entries.isEmpty ? nil : try AppProfiles(enabled: appProfiles?.enabled ?? true, entries: entries)
    }

    public mutating func removeProfile(_ profile: DictationProfile) throws {
        guard let profiles, profiles.entries.contains(profile) else { throw DictationProfiles.Failure.missing }
        let others = profiles.entries.filter { $0 != profile }
        let saved = others.isEmpty ? nil : try DictationProfiles(others)
        if let rules = appProfiles {
            let kept = rules.entries.filter { $0.profile != profile.name }
            appProfiles = kept.isEmpty ? nil : try AppProfiles(enabled: rules.enabled, entries: kept)
        }
        self.profiles = saved
    }
}
