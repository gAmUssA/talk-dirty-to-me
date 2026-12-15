import Foundation

public enum SpeechEngine: String, CaseIterable, Codable, Sendable, Identifiable {
    case gigaam, qwen17, qwen06, parakeet, whisper, appleEnglish, appleRussian
    public var id: String { rawValue }
    public var model: ModelID? { ModelID(rawValue: rawValue) }
    public var locale: Locale? {
        switch self {
        case .appleEnglish: Locale(identifier: "en-US")
        case .appleRussian: Locale(identifier: "ru-RU")
        default: nil
        }
    }
    public var name: String {
        model?.name ?? (self == .appleEnglish ? "Apple Speech · English" : "Apple Speech · Russian")
    }
}

public enum TextEngine: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic, apple, qwen, none
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .automatic: "Automatic"
        case .apple: "Apple Intelligence"
        case .qwen: ModelID.cleanup.name
        case .none: "None"
        }
    }
}

public enum TranscriptStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case verbatim, natural, clean
    public var id: String { rawValue }
    public var name: String { rawValue.capitalized }
    public var detail: String {
        switch self {
        case .verbatim: "Keep the recognizer’s exact words and punctuation."
        case .natural: "Tidy spacing, capitalization and punctuation."
        case .clean: "Remove fillers and repetitions with a local model."
        }
    }
}

public enum Shortcut: String, CaseIterable, Codable, Sendable, Identifiable {
    case optionSpace, controlSpace, controlOptionSpace, commandShiftD, optionShiftD
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .optionSpace: "⌥ Space"
        case .controlSpace: "⌃ Space"
        case .controlOptionSpace: "⌃⌥ Space"
        case .commandShiftD: "⇧⌘ D"
        case .optionShiftD: "⇧⌥ D"
        }
    }
}

public enum CopyLastShortcut: String, CaseIterable, Codable, Sendable, Identifiable {
    case menuOnly, controlOptionC, optionShiftC, controlOptionCommandC
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .menuOnly: "Menu only"
        case .controlOptionC: "⌃⌥ C"
        case .optionShiftC: "⌥⇧ C"
        case .controlOptionCommandC: "⌃⌥⌘ C"
        }
    }
}

public struct Preferences: Codable, Equatable, Sendable {
    public var speech: SpeechEngine = .qwen17
    private var languageOverride: SpeechLanguage?
    public var language: SpeechLanguage {
        get {
            if let languageOverride, speech.languages.contains(languageOverride) { return languageOverride }
            return speech.languages.first ?? .automatic
        }
        set {
            guard speech.languages.count > 1, speech.languages.contains(newValue) else { return }
            languageOverride = newValue == .automatic ? nil : newValue
        }
    }
    public var text: TextEngine = .automatic
    public var fallbackToQwen = true
    public var style: TranscriptStyle = .natural
    public var shortcut: Shortcut = .optionSpace
    public var holdToTalk = false
    public var splitAtPauses = true
    public var microphone: String?
    public var sounds = false
    public var autoPaste = true
    public var copyLast: CopyLastShortcut?
    public var vocabulary: Vocabulary?
    public var onboardingComplete = false

    public init() {}

    public var allowsVocabulary: Bool {
        style == .natural || (style == .clean && text != .none)
    }

    fileprivate var schema: Int {
        if vocabulary != nil { return 6 }
        if copyLast != nil { return 5 }
        return speech == .gigaam ? 4 : 3
    }
}

private struct PreferenceRecord: Codable {
    enum CodingKeys: String, CodingKey {
        case version, preferences
        case schemaVersion = "schema_version"
    }
    let version: Int
    let schemaVersion: Int?
    let preferences: Preferences
}

public struct PreferenceStore {
    enum ReadError: LocalizedError {
        case incompatible
        var errorDescription: String? { "Saved settings are incompatible. Reset them to use this version." }
    }
    private let defaults: UserDefaults
    static let key = "dictation.preferences"

    public init(_ defaults: UserDefaults = .standard) { self.defaults = defaults }

    public func load() throws -> Preferences {
        guard let value = defaults.object(forKey: Self.key) else { return Preferences() }
        guard let data = value as? Data else { throw ReadError.incompatible }
        let record = try JSONDecoder().decode(PreferenceRecord.self, from: data)
        let revision = record.schemaVersion
        guard record.version == 1, [nil, 2, 3, 4, 5, 6].contains(revision),
            (record.preferences.vocabulary != nil) == (revision == 6),
            revision == 6 || (record.preferences.copyLast != nil) == (revision == 5),
            record.preferences.speech != .gigaam || (revision ?? 1) >= 4
        else {
            throw ReadError.incompatible
        }
        if record.schemaVersion == nil || record.schemaVersion == 2 { try save(record.preferences) }
        return record.preferences
    }

    public func save(_ preferences: Preferences) throws {
        let data = try JSONEncoder().encode(
            PreferenceRecord(version: 1, schemaVersion: preferences.schema, preferences: preferences))
        defaults.set(data, forKey: Self.key)
    }
}
