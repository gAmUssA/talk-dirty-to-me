import Foundation
import Testing

@testable import DictationKit

@Test func manualProfilesSwitchOnlyModelLanguageAndStyle() throws {
    var initial = Preferences()
    initial.speech = .gigaam
    initial.language = .english
    initial.style = .natural
    let english = try DictationProfile(name: " Technical  chat ", settings: initial)
    #expect(english.name == "Technical chat")
    initial.language = .automatic
    let both = try DictationProfile(name: "English + Русский", settings: initial)
    initial.speech = .parakeet
    initial.style = .verbatim
    let shell = try DictationProfile(name: "Rex", settings: initial)
    initial.profiles = try DictationProfiles([english, both, shell])
    initial.shortcut = .optionShiftD
    initial.splitAtPauses = false
    initial.microphone = "synthetic-input"
    initial.text = .qwen
    initial.copyLast = .menuOnly
    initial.vocabulary = try Vocabulary([.init("Kubernetes")])
    initial.autoPaste = false
    #expect(initial.activeProfile == shell)
    let technical = english.applying(to: initial)
    var expected = initial
    expected.speech = .gigaam
    expected.language = .english
    expected.style = .natural
    #expect(technical == expected)
    #expect(technical.activeProfile == english)
    let bilingual = both.applying(to: technical)
    #expect(bilingual.speech == .gigaam)
    #expect(bilingual.language == .automatic)
    #expect(bilingual.activeProfile == both)
    #expect(shell.applying(to: bilingual) == initial)
    var session = DictationSession()
    let request = session.begin(initial)
    #expect(request != nil)
    initial = bilingual
    #expect(session.preferences.activeProfile == shell)
    #expect(initial.activeProfile == both)
    initial.style = .clean
    #expect(initial.activeProfile == nil)
}

@Test func profileNamesAndCombinationsMustBeDistinctAndBounded() throws {
    var settings = Preferences()
    for bad in ["", "    ", "two\nlines", "x\u{202e}y", String(repeating: "Я", count: 33)] {
        #expect(throws: DictationProfiles.Failure.self) { try DictationProfile(name: bad, settings: settings) }
    }
    let first = try DictationProfile(name: "Rex", settings: settings)
    let duplicate = try DictationProfile(name: "Terminal", settings: settings)
    settings.speech = .whisper
    let sameLabel = try DictationProfile(name: "rex", settings: settings)
    #expect(throws: DictationProfiles.Failure.nameTaken) { try DictationProfiles([first, sameLabel]) }
    #expect(throws: DictationProfiles.Failure.settingsTaken) { try DictationProfiles([first, duplicate]) }
    #expect(throws: DictationProfiles.Failure.count) { try DictationProfiles([]) }
    var entries: [DictationProfile] = []
    for (index, engine) in SpeechEngine.allCases.enumerated() {
        settings.speech = engine
        entries.append(try DictationProfile(name: "Model \(index)", settings: settings))
        if entries.count == DictationProfiles.limit {
            #expect(try DictationProfiles(entries).entries.count == 8)
            entries.removeFirst()
        }
    }
    settings.style = .verbatim
    entries.append(try DictationProfile(name: "Code", settings: settings))
    #expect(try DictationProfiles(entries).entries.count == 8)
    settings.style = .clean
    entries.append(try DictationProfile(name: "Email", settings: settings))
    #expect(throws: DictationProfiles.Failure.count) { try DictationProfiles(entries) }
}

@Test func profileRecordsCanBeRemovedAndCannotSilentlyChangeOtherSettings() throws {
    let domain = "profile-upgrade-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let key = PreferenceStore.key
    var settings = Preferences()
    for previous in 3...6 {
        if previous == 4 { settings.speech = .gigaam }
        if previous == 5 { settings.copyLast = .menuOnly }
        if previous == 6 { settings.vocabulary = try Vocabulary([.init("gRPC")]) }
        try store.save(settings)
        let before = try store.load()
        #expect(before.profiles == nil)
        settings.profiles = try DictationProfiles([.init(name: "Rex", settings: before)])
        try store.save(settings)
        let data = try #require(defaults.data(forKey: key))
        var record = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(record["schema_version"] as? Int == 7)
        #expect(try store.load() == settings)
        record["schema_version"] = previous
        let invalid = try JSONSerialization.data(withJSONObject: record)
        defaults.set(invalid, forKey: key)
        #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
        #expect(defaults.data(forKey: key) == invalid)
        settings.profiles = nil
        try store.save(settings)
        #expect(try store.load() == before)
        let restored = try #require(defaults.data(forKey: key))
        let old = try #require(JSONSerialization.jsonObject(with: restored) as? [String: Any])
        #expect(old["schema_version"] as? Int == previous)
    }
}

@Test func profileDecoderRejectsInvalidNamesAndUnsupportedLanguageHints() {
    for raw in [
        #"{"name":"Bad","speech":"parakeet","language":"english","style":"verbatim"}"#,
        #"{"name":"Bad","speech":"gigaam-dev","language":"russian","style":"natural"}"#,
        #"{"name":"Bad","speech":"gigaam-dev-10k","language":"english","style":"natural"}"#,
        #"{"name":"Bad","speech":"appleRussian","language":"automatic","style":"verbatim"}"#,
        #"{"name":"  Bad ","speech":"qwen17","language":"russian","style":"clean"}"#,
        #"{"name":"","speech":"gigaam","language":"english","style":"clean"}"#
    ] {
        #expect(throws: DictationProfiles.Failure.self) {
            try JSONDecoder().decode(DictationProfile.self, from: Data(raw.utf8))
        }
    }
}
