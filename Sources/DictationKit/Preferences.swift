import Foundation

public enum SpeechEngine: String, CaseIterable, Codable, Sendable, Identifiable {
    case gigaam
    case tinyASR = "tinyasr"
    case gigaamDev = "gigaam-dev"
    case gigaamDev10K = "gigaam-dev-10k"
    case qwen17, qwen06, parakeet, whisper, appleEnglish, appleRussian
    public var id: String { rawValue }
    public var model: ModelID? { ModelID(rawValue: rawValue) }
    fileprivate var minimumRevision: Int {
        switch self {
        case .gigaamDev, .gigaamDev10K: 8
        case .tinyASR: 12
        case .gigaam: 4
        default: 3
        }
    }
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
    private var microphoneChannels: [String: Int]?
    public var sounds = false
    public var autoPaste = true
    public var copyLast: CopyLastShortcut?
    public var vocabulary: Vocabulary?
    public var profiles: DictationProfiles?
    public internal(set) var appProfiles: AppProfiles?
    public var onboardingComplete = false

    public init() {}

    public var allowsVocabulary: Bool {
        style == .natural || (style == .clean && text != .none)
    }

    public func channel(for device: String) -> Int { microphoneChannels?[device] ?? 1 }

    public mutating func chooseChannel(_ channel: Int, for device: String) throws {
        guard !device.isEmpty, channel > 0, UInt32(exactly: channel) != nil else {
            throw DictationError.channelUnavailable
        }
        var choices = microphoneChannels ?? [:]
        choices[device] = channel == 1 ? nil : channel
        microphoneChannels = choices.isEmpty ? nil : choices
    }

    fileprivate var schema: Int {
        var revision = speech.minimumRevision
        if copyLast != nil { revision = max(revision, 5) }
        if vocabulary != nil { revision = max(revision, 6) }
        if let profiles {
            revision = max(revision, 7, profiles.entries.map(\.speech.minimumRevision).max() ?? 0)
        }
        if microphoneChannels != nil { revision = max(revision, 9) }
        if appProfiles != nil { revision = max(revision, 10) }
        let profileLanguage = profiles?.entries.contains { $0.language.requiresLanguageRevision }
        if languageOverride?.requiresLanguageRevision == true || profileLanguage == true {
            revision = max(revision, 11)
        }
        return revision
    }

    fileprivate func supports(revision: Int?) -> Bool {
        if let microphoneChannels {
            guard !microphoneChannels.isEmpty,
                microphoneChannels.allSatisfy({
                    !$0.key.isEmpty && $0.value > 1 && UInt32(exactly: $0.value) != nil
                })
            else { return false }
        }
        if let appProfiles, !appProfiles.referencesOnly(profiles) { return false }
        return switch revision {
        case nil, 2, 3: schema == 3
        case 4: schema <= 4
        case 5, 6, 7, 8, 9, 10, 11, 12: revision == schema
        default: false
        }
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
    private let previewDomain: String?
    static let key = "dictation.preferences"

    public init() {
        self.init(.standard, previewDomain: Self.previewDomain(for: Bundle.main.bundleIdentifier))
    }

    public init(_ defaults: UserDefaults) { self.init(defaults, previewDomain: nil) }

    init(_ defaults: UserDefaults, previewDomain: String?) {
        self.defaults = defaults
        self.previewDomain = previewDomain
    }

    static func previewDomain(for identifier: String?) -> String? {
        identifier == "io.gamov.TalkDirtyToMe" ? "com.gamov.TalkDirtyToMe" : nil
    }

    public func load() throws -> Preferences {
        let current = defaults.object(forKey: Self.key)
        let value = current ?? previewDomain.flatMap { defaults.persistentDomain(forName: $0)?[Self.key] }
        guard let value else { return Preferences() }
        guard let data = value as? Data else { throw ReadError.incompatible }
        let record = try JSONDecoder().decode(PreferenceRecord.self, from: data)
        guard record.version == 1, record.preferences.supports(revision: record.schemaVersion) else {
            throw ReadError.incompatible
        }
        if current == nil || record.schemaVersion == nil || record.schemaVersion == 2 {
            try save(record.preferences)
        }
        return record.preferences
    }

    public func save(_ preferences: Preferences) throws {
        guard preferences.supports(revision: preferences.schema) else { throw ReadError.incompatible }
        let data = try JSONEncoder().encode(
            PreferenceRecord(version: 1, schemaVersion: preferences.schema, preferences: preferences))
        defaults.set(data, forKey: Self.key)
    }
}
