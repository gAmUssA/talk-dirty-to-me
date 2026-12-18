import Foundation
import Testing

@testable import DictationKit

@Test func copyLastIsAnExplicitSettingAndCannotBeEnabledByOldRecords() throws {
    let domain = "recovery-record-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    var settings = try store.load()
    #expect(settings.copyLast == nil)
    settings.speech = .gigaam
    settings.language = .english
    for choice in CopyLastShortcut.allCases {
        settings.copyLast = choice
        try store.save(settings)
        #expect(try store.load() == settings)
        let saved = try #require(defaults.data(forKey: PreferenceStore.key))
        var record = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
        #expect(record["schema_version"] as? Int == 5)
        record["schema_version"] = 4
        let invalid = try JSONSerialization.data(withJSONObject: record)
        defaults.set(invalid, forKey: PreferenceStore.key)
        #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
        #expect(defaults.data(forKey: PreferenceStore.key) == invalid)
    }
    settings.copyLast = nil
    try store.save(settings)
    let data = try #require(defaults.data(forKey: PreferenceStore.key))
    let restored = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(restored["schema_version"] as? Int == 4)
    #expect(try store.load() == settings)
}

@Test func legacyLocationUpgradesWithoutCreatingAnAbsentDrive() throws {
    let base = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: base) } catch { Issue.record(error) }
    }
    let file = base.appending(path: "storage.json")
    let location = ModelLocation(base: base)
    let legacy = Data(#"{"version":1,"path":"/Volumes/Example/Models"}"#.utf8)
    try legacy.write(to: file)
    #expect(try location.load().path == "/Volumes/Example/Models")
    let record = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any]
    #expect(record?["schema_version"] as? Int == 2)
    #expect(try location.load().path == "/Volumes/Example/Models")
    for invalid in [
        #"{"version":1,"schema_version":99,"path":"/Volumes/Example"}"#,
        #"{"version":1,"path":"/"}"#,
        #"{"version":1,"path":"/example/.."}"#,
        #"{"version":1,"path":"relative"}"#
    ] {
        let data = Data(invalid.utf8)
        try data.write(to: file)
        #expect(throws: StorageError.location) { try location.load() }
        #expect(try Data(contentsOf: file) == data)
    }
}

@Test func gigaAMSelectionRoundTripsAndOlderEnginesKeepTheirRecordFormat() throws {
    let domain = "gigaam-record-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let key = PreferenceStore.key
    var settings = try store.load()
    #expect(settings.speech == .qwen17)
    settings.speech = .gigaam
    settings.language = .english
    settings.holdToTalk = true
    settings.onboardingComplete = true
    try store.save(settings)
    #expect(try store.load() == settings)
    let saved = try #require(defaults.data(forKey: key))
    var record = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
    #expect(record["schema_version"] as? Int == 4)
    for invalid in [nil, 2, 3, 5] as [Int?] {
        record["schema_version"] = invalid
        let data = try JSONSerialization.data(withJSONObject: record)
        defaults.set(data, forKey: key)
        #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
        #expect(defaults.data(forKey: key) == data)
    }
    settings.speech = .whisper
    try store.save(settings)
    let previous = try #require(defaults.data(forKey: key))
    let restored = try #require(JSONSerialization.jsonObject(with: previous) as? [String: Any])
    #expect(restored["schema_version"] as? Int == 3)
    #expect(try store.load() == settings)
}

@Test(arguments: ["gigaam-dev", "gigaam-dev-10k"])
func gigaAMDevGuardsActiveAndSavedSelections(id: String) throws {
    let engine = try #require(SpeechEngine(rawValue: id))
    let domain = "dev-record-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    func check(_ settings: Preferences, revision: Int) throws {
        try store.save(settings)
        #expect(try store.load() == settings)
        let key = PreferenceStore.key
        let data = try #require(defaults.data(forKey: key))
        var record = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(record["schema_version"] as? Int == revision)
        for alternate in [nil, 2, 3, 4, 5, 6, 7, 8, 9] as [Int?] where alternate != revision {
            record["schema_version"] = alternate
            let invalid = try JSONSerialization.data(withJSONObject: record)
            defaults.set(invalid, forKey: key)
            #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
            #expect(defaults.data(forKey: key) == invalid)
        }
    }
    var settings = Preferences()
    settings.speech = .gigaam
    settings.language = .english
    let general = try DictationProfile(name: "General", settings: settings)
    settings.speech = engine
    settings.language = .russian
    #expect(settings.language == .automatic)
    try check(settings, revision: 8)
    let dev = try DictationProfile(name: "Prompts", settings: settings)
    settings.copyLast = .menuOnly
    settings.vocabulary = try Vocabulary([.init("Kubernetes")])
    try check(settings, revision: 8)
    settings.copyLast = nil
    settings.vocabulary = nil
    settings.profiles = try DictationProfiles([general, dev])
    try check(settings, revision: 8)
    settings.speech = .gigaam
    #expect(settings.language == .english)
    try check(settings, revision: 8)
    #expect(dev.applying(to: settings).activeProfile == dev)
    settings.profiles = try DictationProfiles([general])
    try check(settings, revision: 7)
    settings.profiles = nil
    try check(settings, revision: 4)
}

@Test func legacyPreferencesMigrateAndNewerSchemasStayUntouched() throws {
    let domain = "dictation-record-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    var settings = Preferences()
    settings.speech = .parakeet
    settings.microphone = "fixture-input"
    settings.shortcut = .optionShiftD
    settings.holdToTalk = true
    let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings))
    let key = PreferenceStore.key
    defaults.set(
        try JSONSerialization.data(withJSONObject: ["version": 1, "preferences": encoded]), forKey: key)
    #expect(try store.load() == settings)
    let upgraded = try #require(defaults.data(forKey: key))
    var record = try #require(JSONSerialization.jsonObject(with: upgraded) as? [String: Any])
    #expect(record["schema_version"] as? Int == 3)
    record["schema_version"] = 2
    defaults.set(try JSONSerialization.data(withJSONObject: record), forKey: key)
    #expect(try store.load() == settings)
    let migrated = try #require(defaults.data(forKey: key))
    let current = try #require(JSONSerialization.jsonObject(with: migrated) as? [String: Any])
    #expect(current["schema_version"] as? Int == 3)
    record["schema_version"] = 45
    let future = try JSONSerialization.data(withJSONObject: record)
    defaults.set(future, forKey: key)
    #expect(throws: PreferenceStore.ReadError.self) { try store.load() }
    #expect(defaults.data(forKey: key) == future)
}

@Test func corpusCompatibilityAndRawLanguageNames() throws {
    let sample = Corpus.Sample(file: "one.caf", language: .russian, reference: "Проверка", switched: [])
    let versioned = try JSONEncoder().encode(Corpus(synthetic: true, samples: [sample]))
    var record = try #require(JSONSerialization.jsonObject(with: versioned) as? [String: Any])
    #expect(record["schema_version"] as? Int == 2)
    #expect(Corpus.Language.english.rawValue == "en")
    #expect(Corpus.Language.russian.rawValue == "ru")
    func read() throws -> Corpus {
        try JSONDecoder().decode(Corpus.self, from: JSONSerialization.data(withJSONObject: record))
    }
    #expect(try read().validate())
    record["schema_version"] = 3
    #expect(try !read().validate())
    record["schema_version"] = nil
    #expect(try read().validate())
}
