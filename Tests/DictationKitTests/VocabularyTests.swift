import Foundation
import Testing

@testable import DictationKit

@Test func vocabularyMatchesOnlySpokenWholeNamesAndPreservesPunctuation() throws {
    let words = try Vocabulary([
        .init("Kubernetes", heardAs: "кубернетес"),
        .init("gRPC", heardAs: "джи ар пи си"),
        .init("gAmUssA"),
        .init("C++", heardAs: "си плюс плюс"),
        .init("C#"),
        .init("Node.js"),
        .init("Élodie")
    ])
    #expect(words.applying(to: "Проверь «Кубернетес», GRPC и gamussa!") == "Проверь «Kubernetes», gRPC и gAmUssA!")
    #expect(words.applying(to: "джи ар пи си. Си плюс ПЛЮС?") == "gRPC. C++?")
    #expect(words.applying(to: "c#, node.js и e\u{301}lodie.") == "C#, Node.js и Élodie.")
    #expect(words.applying(to: "check kubernetes: (grpc)") == "check Kubernetes: (gRPC)")
    #expect(words.applying(to: "Проверь настройки.") == "Проверь настройки.")
    #expect(words.applying(to: "") == "")
}

@Test func vocabularyDoesNotCorrectPartsOfIdentifiersAddressesOrCommands() throws {
    let words = try Vocabulary([.init("Kafka", heardAs: "кафка"), .init("API"), .init("Kubernetes")])
    for token in [
        "kafkas", "okafka", "кафкам", "кафка2", "kafkaAPI", "кафкаTest", "kaфka", "kafka_1", "my-kafka",
        "api.kafka", "kafka.io.", "--kafka", "--topic=kafka", "kafka://server", "https://a.io/kafka",
        "api@kafka", "@kafka", "#kafka", "dir/kafka", "/api/kafka/", "~/.kafka", "C:\\kafka", "kafka:port",
        "`use api kafka`", "`kafka`", "<api>", "kafka()", "api::kafka", ".kafka", "$kafka", "kafka+api"
    ] {
        let line = "До \(token) после."
        #expect(words.applying(to: line) == line)
    }
    #expect(words.applying(to: "api, `кафка и api`, kubernetes.") == "API, `кафка и api`, Kubernetes.")
}

@Test func vocabularyPrefersLongestPhraseAndNeverChainsReplacements() throws {
    let words = try Vocabulary([
        .init("Swift"),
        .init("SwiftUI", heardAs: "swift ui"),
        .init("SwiftUI Kit", heardAs: "swift ui kit"),
        .init("UIFramework", heardAs: "swiftui framework")
    ])
    #expect(words.applying(to: "swift ui kit, swift ui и swift.") == "SwiftUI Kit, SwiftUI и Swift.")
    #expect(words.applying(to: "swift  ui framework") == "SwiftUI framework")
    #expect(words.applying(to: "swift, ui\nswift\nui") == "Swift, ui\nSwift\nui")
    #expect(try Vocabulary(words.entries, enabled: false).applying(to: "swift ui") == "swift ui")
}

@Test func vocabularyRejectsUnsafeOrAmbiguousEntries() throws {
    let term = try Vocabulary.Entry("  Visual   Studio Code ", heardAs: " вс код ")
    #expect(term.spelling == "Visual Studio Code")
    #expect(term.heardAs == "вс код")
    #expect(try Vocabulary.Entry("Rex", heardAs: "   ").heardAs == nil)
    for invalid in [
        "", " ", "123", "bad\nline", "a\tb", "na\u{200b}me", "--force", "bad/path", "a;b", "x&&y",
        "x|y", "u@host", "<arg>", "a=b", "a..b", "-name", "x+++", "ka#fka", "name.", "$(command)",
        "one two three four five six seven", String(repeating: "Я", count: 65)
    ] {
        #expect(throws: Vocabulary.Failure.self) { try Vocabulary.Entry(invalid) }
        if !invalid.trimmingCharacters(in: .whitespaces).isEmpty {
            #expect(throws: Vocabulary.Failure.self) { try Vocabulary.Entry("Swift", heardAs: invalid) }
        }
    }
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary([]) }
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary([term, term]) }
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary([term, .init("ВС КОД")]) }
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary([term, .init("VS Code", heardAs: "вс код")]) }
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary.Entry("Kafka", heardAs: "kafka") }
    let full = try (1...64).map { try Vocabulary.Entry("Name\($0)") }
    #expect(try Vocabulary(full).entries.count == 64)
    #expect(throws: Vocabulary.Failure.self) { try Vocabulary(full + [.init("OneMore")]) }
}

@Test func vocabularyPreservesCleanDecisionsAndOriginalWordsOnFallback() throws {
    var settings = Preferences()
    settings.style = .clean
    settings.vocabulary = try Vocabulary([.init("Kubernetes", heardAs: "кубернетес")])
    for outcome in [Transcript.Outcome.approved, .declined, .unchanged] {
        let edited = Transcript("Проверь кубернетес.", processor: .qwen, notice: "Local", outcome: outcome)
        let corrected = edited.applyingVocabulary(settings)
        #expect(corrected.text == "Проверь Kubernetes.")
        #expect(corrected.beforeVocabulary == "Проверь кубернетес.")
        #expect(corrected.outcome == outcome)
        #expect(corrected.notice == "Local")
        #expect(corrected.processor == .qwen)
        #expect(corrected.applyingVocabulary(settings) == corrected)
    }
    let fallback = Transcript("кубернетес", outcome: .fallback)
    #expect(fallback.applyingVocabulary(settings) == fallback)
    settings.text = .none
    let original = Transcript("кубернетес")
    #expect(original.applyingVocabulary(settings) == original)
}

@Test func vocabularySnapshotsExpireWhenARequestEnds() throws {
    var session = DictationSession()
    var settings = Preferences()
    settings.vocabulary = try Vocabulary([.init("SwiftUI")])
    let request = session.begin(settings)
    let first = try #require(request)
    settings.vocabulary = nil
    #expect(session.preferences.vocabulary?.entries.first?.spelling == "SwiftUI")
    let ended = session.end(first)
    #expect(ended)
    #expect(session.preferences.vocabulary == nil)
    settings.vocabulary = try Vocabulary([.init("gRPC")])
    let second = session.begin(settings)
    #expect(second != nil)
    session.cancel()
    #expect(session.preferences.vocabulary == nil)
}

@Test func vocabularyRefusesIncompatibleOrDamagedDataWithoutRewritingIt() throws {
    let domain = "invalid-words-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let key = PreferenceStore.key
    var settings = Preferences()
    settings.vocabulary = try Vocabulary([.init("SwiftUI", heardAs: "swift ui")])
    try store.save(settings)
    let encoded = try #require(defaults.data(forKey: key))
    let original = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    let fields = try #require(original["preferences"] as? [String: Any])
    func reject(_ damaged: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: damaged)
        defaults.set(data, forKey: key)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(defaults.data(forKey: key) == data)
    }
    for version in [1, 2, 3, 4, 5, 7] {
        var wrong = original
        wrong["schema_version"] = version
        try reject(wrong)
    }
    for list in [
        [], [["spelling": "-x"]], [["spelling": "Rex"], ["spelling": "rex"]],
        [["spelling": "SwiftUI", "heardAs": "  bad"]]
    ] {
        var damaged = fields
        damaged["vocabulary"] = ["entries": list, "enabled": true]
        var record = original
        record["preferences"] = damaged
        try reject(record)
    }
}

@Test func vocabularyPreferencesGateNewRecordsAndRestorePreviousFormatsOnDeletion() throws {
    let domain = "words-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let key = PreferenceStore.key
    func revision() throws -> Int {
        let data = try #require(defaults.data(forKey: key))
        return try #require((JSONSerialization.jsonObject(with: data) as? [String: Any])?["schema_version"] as? Int)
    }
    var settings = try store.load()
    #expect(settings.vocabulary == nil)
    for version in 3...5 {
        if version == 4 { settings.speech = .gigaam }
        if version == 5 { settings.copyLast = .optionShiftC }
        try store.save(settings)
        #expect(try revision() == version)
        let original = try store.load()
        settings.vocabulary = try Vocabulary([.init("Kafka", heardAs: "кафка")], enabled: version == 4)
        try store.save(settings)
        #expect(try revision() == 6)
        #expect(try store.load() == settings)
        settings.vocabulary = nil
        try store.save(settings)
        #expect(try revision() == version)
        #expect(try store.load() == original)
    }
}
