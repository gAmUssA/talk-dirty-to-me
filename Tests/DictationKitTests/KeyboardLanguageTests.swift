import Foundation
import Testing

@testable import DictationKit

@Test(arguments: [
    ("en", SpeechLanguage.english), ("EN-us", .english), ("en_001", .english),
    ("ru", .russian), ("ru-RU", .russian), ("ru_UA", .russian),
    ("uk", .ukrainian), ("UK-UA", .ukrainian), ("uk-Cyrl-UA", .ukrainian)
])
func keyboardReadsTheLanguageRatherThanTheRegion(tag: String, language: SpeechLanguage) {
    #expect(SpeechLanguage.keyboardLanguage(primaryTag: tag) == language)
}

@Test func keyboardRejectsUnknownOrInvalidInput() {
    #expect(SpeechLanguage.keyboardLanguage(primaryTag: nil) == nil)
    for tag in ["", "und", "ua", "uk-", "en??", "enough", "UK English", "fr-CA", "de-RU", "ja", "en--us", "ru,uk"] {
        #expect(SpeechLanguage.keyboardLanguage(primaryTag: tag) == nil)
    }
}

@Test(arguments: SpeechEngine.allCases)
func onlyAdvertiseSupportedSpeechLanguages(engine: SpeechEngine) {
    var settings = Preferences()
    settings.speech = engine
    let expected: [SpeechLanguage] =
        switch engine {
        case .gigaam, .qwen06, .qwen17: [.automatic, .keyboard, .english, .russian]
        case .whisper, .tinyASR: [.automatic, .keyboard, .english, .russian, .ukrainian]
        case .appleEnglish: [.english]
        case .appleRussian: [.russian]
        case .parakeet, .gigaamDev, .gigaamDev10K: [.automatic]
        }
    #expect(engine.languages == expected)
    for value in SpeechLanguage.allCases {
        let previous = settings.language
        settings.language = value
        #expect(settings.language == (expected.contains(value) ? value : previous))
        let request = SpeechRequest(settings)
        #expect(request.language != .keyboard)
        #expect(request.language == (settings.language == .keyboard ? .automatic : settings.language))
        if request.language == .ukrainian {
            #expect(engine == .whisper || engine == .tinyASR)
            #expect(request.decoderHint(segmentCount: 1) == "uk")
            #expect(request.decoding == .continuous)
        }
    }
}

@Test(arguments: [SpeechLanguage.keyboard, .ukrainian])
func languageRevisionCoversHiddenChoicesAndProfiles(language: SpeechLanguage) throws {
    let domain = "language-record-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    func verify(_ settings: Preferences, revision: Int) throws {
        try store.save(settings)
        let data = try #require(defaults.data(forKey: PreferenceStore.key))
        #expect(try store.load() == settings)
        var record = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(record["schema_version"] as? Int == revision)
        for wrong in [10, 11, 12] where wrong != revision {
            record["schema_version"] = wrong
            let invalid = try JSONSerialization.data(withJSONObject: record)
            defaults.set(invalid, forKey: PreferenceStore.key)
            #expect(throws: PreferenceStore.ReadError.self) { try store.load() }
            #expect(defaults.data(forKey: PreferenceStore.key) == invalid)
        }
    }
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = language
    let profile = try DictationProfile(name: "Letters", settings: settings)
    try verify(settings, revision: 11)
    settings.speech = .parakeet
    #expect(settings.language == .automatic)
    try verify(settings, revision: 11)
    settings.speech = .whisper
    #expect(settings.language == language)
    settings.language = .automatic
    try verify(settings, revision: 3)
    settings.profiles = try DictationProfiles([profile])
    try verify(settings, revision: 11)
    try settings.assign(profile, to: "example.Letters")
    try verify(settings, revision: 11)
    try settings.removeProfile(profile)
    try verify(settings, revision: 3)
}

@Test(arguments: [(SpeechEngine.gigaam, SpeechLanguage.ukrainian), (.gigaamDev, .keyboard)])
func profileRejectsUnsupportedLanguageChoices(engine: SpeechEngine, language: SpeechLanguage) throws {
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = language
    let profile = try DictationProfile(name: "Letters", settings: settings)
    let data = try JSONEncoder().encode(profile)
    #expect(try JSONDecoder().decode(DictationProfile.self, from: data) == profile)
    var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    fields["speech"] = engine.rawValue
    let invalid = try JSONSerialization.data(withJSONObject: fields)
    #expect(throws: DictationProfiles.Failure.invalidLanguage) {
        try JSONDecoder().decode(DictationProfile.self, from: invalid)
    }
}

@Test func ukrainianCorpusRequiresItsOwnRevision() throws {
    let sample = Corpus.Sample(file: "test.wav", language: .ukrainian, reference: "Гарного дня", switched: [])
    let corpus = Corpus(synthetic: true, samples: [sample])
    #expect(corpus.validate())
    #expect(corpus.schemaVersion == 3)
    #expect(sample.language.rawValue == "uk")
    let data = try JSONEncoder().encode(corpus)
    var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    for version: Int? in [nil, 1, 2, 3, 4] {
        fields["schema_version"] = version
        let encoded = try JSONSerialization.data(withJSONObject: fields)
        let read = try JSONDecoder().decode(Corpus.self, from: encoded)
        #expect(read.validate() == (version == 3))
    }
}
