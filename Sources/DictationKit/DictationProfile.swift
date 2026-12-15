import Foundation

public struct DictationProfile: Codable, Equatable, Identifiable, Sendable {
    public let name: String
    public let speech: SpeechEngine
    public let language: SpeechLanguage
    public let style: TranscriptStyle
    public var id: String { name }

    public init(name: String, settings: Preferences) throws {
        self.name = try Self.validated(name)
        speech = settings.speech
        language = settings.language
        style = settings.style
    }

    public init(from decoder: any Decoder) throws {
        let record = try decoder.container(keyedBy: CodingKeys.self)
        name = try record.decode(String.self, forKey: .name)
        speech = try record.decode(SpeechEngine.self, forKey: .speech)
        language = try record.decode(SpeechLanguage.self, forKey: .language)
        style = try record.decode(TranscriptStyle.self, forKey: .style)
        guard try Self.validated(name) == name else { throw DictationProfiles.Failure.invalidName }
        guard speech.languages.contains(language) else { throw DictationProfiles.Failure.invalidLanguage }
    }

    private static func validated(_ value: String) throws -> String {
        let name = value.precomposedStringWithCanonicalMapping.split(separator: " ").joined(separator: " ")
        guard !name.isEmpty, name.count <= 32, name.utf8.count <= 128,
            name.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil,
            name.contains(where: { $0.isLetter || $0.isNumber })
        else { throw DictationProfiles.Failure.invalidName }
        return name
    }

    public func matches(_ settings: Preferences) -> Bool {
        speech == settings.speech && language == settings.language && style == settings.style
    }

    public func applying(to settings: Preferences) -> Preferences {
        var changed = settings
        changed.speech = speech
        changed.language = language
        changed.style = style
        return changed
    }
}

public struct DictationProfiles: Codable, Equatable, Sendable {
    public static let limit = 8
    public let entries: [DictationProfile]

    public enum Failure: LocalizedError {
        case invalidName, invalidLanguage, nameTaken, settingsTaken, count, missing

        public var errorDescription: String? {
            switch self {
            case .invalidName: "Use a single line of up to 32 characters with at least one letter or number."
            case .invalidLanguage: "This model does not support the saved language choice."
            case .nameTaken: "A profile already uses this name. Choose a different name."
            case .settingsTaken: "These settings already have a profile."
            case .count: "Save up to \(DictationProfiles.limit) profiles. Remove one to make room."
            case .missing: "This profile has changed. Open Profiles and try again."
            }
        }
    }

    public init(_ entries: [DictationProfile]) throws {
        guard (1...Self.limit).contains(entries.count) else { throw Failure.count }
        var names = Set<String>()
        for (index, entry) in entries.enumerated() {
            guard names.insert(entry.name.lowercased()).inserted else { throw Failure.nameTaken }
            let duplicate = entries[..<index].contains {
                $0.speech == entry.speech && $0.language == entry.language && $0.style == entry.style
            }
            if duplicate { throw Failure.settingsTaken }
        }
        self.entries = entries
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        try self.init(container.decode([DictationProfile].self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(entries)
    }
}

extension Preferences {
    public var activeProfile: DictationProfile? { profiles?.entries.first { $0.matches(self) } }
}
