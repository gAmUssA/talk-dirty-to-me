import Foundation
import Testing

@testable import DictationKit

private let testAppID = "org.example.typing"

@Test(arguments: [SpeechEngine.whisper, .tinyASR, .qwen17, .qwen06, .gigaam])
func keyboardResolvesOnceForTheActiveModel(engine: SpeechEngine) throws {
    var settings = Preferences()
    settings.speech = engine
    settings.language = .keyboard
    for keyboard in [nil, .automatic, .keyboard, .english, .russian, .ukrainian] as [SpeechLanguage?] {
        var session = DictationSession()
        var source = keyboard
        var reads = 0
        let request = session.begin(settings) {
            reads += 1
            return source
        }
        let id = try #require(request)
        let duplicate = session.begin(settings) {
            reads += 1
            return source
        }
        #expect(duplicate == nil)
        source = .russian
        #expect(session.recordingLanguage == nil)
        let tooEarly = session.chooseLanguage(.english, request: id)
        #expect(!tooEarly)
        let ready = session.ready(id)
        #expect(ready)
        #expect(reads == 1)
        let options = try #require(session.recordingLanguage)
        let supported = engine == .whisper || engine == .tinyASR ? ["en", "ru", "uk"] : ["en", "ru"]
        let hint = keyboard?.code.flatMap { supported.contains($0) ? $0 : nil }
        #expect(options.choices.compactMap(\.code) == supported)
        #expect(options.choices.first == .automatic)
        #expect(!options.choices.contains(.keyboard))
        #expect(options.keyboard == options.selected)
        #expect(options.request == id)
        #expect(options.selected == (hint == nil ? .automatic : keyboard))
        let stopped = session.stop()
        #expect(stopped)
        let speech = SpeechRequest(session.preferences)
        #expect(speech.language.code == hint)
        let splits = engine != .gigaam && engine != .tinyASR && hint == nil
        #expect(speech.decoding == (splits ? .phrases : .continuous))
        #expect(settings.language == .keyboard)
    }
}

@Test func stoppingDuringPreparationFreezesTheKeyboardChoiceBeforeProcessing() throws {
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = .keyboard
    var session = DictationSession()
    let start = session.begin(settings) { .ukrainian }
    let id = try #require(start)
    let stopped = session.stop()
    #expect(!stopped)
    let ready = session.ready(id)
    try #require(ready)
    #expect(session.phase == .processing)
    #expect(session.recordingLanguage == nil)
    let changed = session.chooseLanguage(.russian, request: id)
    #expect(!changed)
    #expect(SpeechRequest(session.preferences).decoderHint(segmentCount: 1) == "uk")
}

@Test func oneRecordingChoiceDoesNotChangeTheNextRecordingOrItsProfile() throws {
    var settings = Preferences()
    settings.speech = .whisper
    settings.language = .keyboard
    let profile = try DictationProfile(name: "Keyboard", settings: settings)
    settings.profiles = try DictationProfiles([profile])
    try settings.assign(profile, to: testAppID)
    settings.speech = .gigaam
    settings.language = .russian
    var session = DictationSession()
    let id = try startAssignedKeyboardSession(settings, session: &session, keyboard: .ukrainian)
    #expect(session.preferences.language == .ukrainian)
    #expect(session.preferences.speech == .whisper)
    let policyChange = session.chooseLanguage(.keyboard, request: id)
    #expect(!policyChange)
    let stale = session.chooseLanguage(.english, request: UUID())
    #expect(!stale)
    let english = session.chooseLanguage(.english, request: id)
    #expect(english)
    #expect(session.recordingLanguage?.selected == .english)
    #expect(session.recordingLanguage?.keyboard == .ukrainian)
    let automatic = session.chooseLanguage(.automatic, request: id)
    #expect(automatic)
    #expect(SpeechRequest(session.preferences).decoding == .phrases)
    let russian = session.chooseLanguage(.russian, request: id)
    #expect(russian)
    let stopped = session.stop()
    #expect(stopped)
    #expect(session.recordingLanguage == nil)
    let tooLate = session.chooseLanguage(.english, request: id)
    #expect(!tooLate)
    #expect(SpeechRequest(session.preferences).decoderHint(segmentCount: 1) == "ru")
    #expect(session.assignedProfile?.language == .keyboard)
    #expect(session.preferences.profiles?.entries == [profile])
    let finished = session.end(id)
    #expect(finished)
    let second = try startAssignedKeyboardSession(settings, session: &session, keyboard: .english)
    let oldRequest = session.chooseLanguage(.russian, request: id)
    #expect(!oldRequest)
    #expect(session.preferences.language == .english)
    session.cancel()
    #expect(session.recordingLanguage == nil)
    let cancelled = session.chooseLanguage(.ukrainian, request: second)
    #expect(!cancelled)
    #expect(settings.speech == .gigaam)
    #expect(settings.language == .russian)
    #expect(settings.profile(for: testAppID) == profile)
}

@Test func onlyActiveKeyboardChoicesReadTheSource() throws {
    var settings = Preferences()
    settings.language = .keyboard
    let keyboard = try DictationProfile(name: "Keyboard", settings: settings)
    settings.language = .russian
    let manual = try DictationProfile(name: "Manual", settings: settings)
    settings.profiles = try DictationProfiles([keyboard, manual])
    var session = DictationSession()
    var reads = 0
    func capture(practice: Bool = false) throws {
        let start = session.begin(settings, practice: practice) {
            reads += 1
            return .english
        }
        let id = try #require(start)
        if !practice {
            let resolved = session.resolveProfile(for: testAppID, request: id)
            #expect(resolved)
        }
        let ready = session.ready(id)
        #expect(ready)
    }
    try capture()
    #expect(reads == 0)
    #expect(session.recordingLanguage?.keyboard == nil)
    let unsupported = session.chooseLanguage(.ukrainian, request: try #require(session.request))
    #expect(!unsupported)
    session.cancel()
    try settings.assign(manual, to: testAppID)
    try capture()
    #expect(reads == 0)
    session.cancel()
    try settings.assign(keyboard, to: testAppID)
    try capture(practice: true)
    #expect(reads == 0)
    #expect(session.preferences.language == .russian)
    session.cancel()
    settings.usesAppProfiles = false
    try capture()
    #expect(reads == 0)
    session.cancel()
}

@Test func practiceUsesTheDefaultAndAFixedAssignmentOverridesTheKeyboard() throws {
    var settings = Preferences()
    settings.language = .russian
    let manual = try DictationProfile(name: "Manual", settings: settings)
    settings.profiles = try DictationProfiles([manual])
    try settings.assign(manual, to: testAppID)
    settings.language = .keyboard
    var session = DictationSession()
    let first = session.begin(settings, practice: true) { .english }
    let practiceID = try #require(first)
    let practiceReady = session.ready(practiceID)
    #expect(practiceReady)
    #expect(session.preferences.language == .english)
    session.cancel()
    let second = session.begin(settings) { .english }
    let id = try #require(second)
    let resolved = session.resolveProfile(for: testAppID, request: id)
    let ready = session.ready(id)
    #expect(resolved && ready)
    #expect(session.recordingLanguage?.keyboard == nil)
    #expect(session.preferences.language == .russian)
}

private func startAssignedKeyboardSession(
    _ settings: Preferences, session: inout DictationSession, keyboard: SpeechLanguage
) throws -> UUID {
    var reads = 0
    let start = session.begin(settings) {
        reads += 1
        return keyboard
    }
    let id = try #require(start)
    let resolved = session.resolveProfile(for: testAppID, request: id)
    #expect(resolved)
    let ready = session.ready(id)
    #expect(ready)
    #expect(reads == 1)
    return id
}

@Test(arguments: [SpeechEngine.gigaamDev, .gigaamDev10K, .parakeet, .appleEnglish, .appleRussian])
func fixedModelsNeverReadTheKeyboardOrAcceptAnOverride(engine: SpeechEngine) throws {
    var settings = Preferences()
    settings.language = .keyboard
    settings.speech = engine
    var session = DictationSession()
    var reads = 0
    let start = session.begin(settings) {
        reads += 1
        return .english
    }
    let id = try #require(start)
    let ready = session.ready(id)
    #expect(ready)
    #expect(reads == 0)
    #expect(session.recordingLanguage == nil)
    let override = session.chooseLanguage(.english, request: id)
    #expect(!override)
    #expect(session.preferences.language == engine.languages.first)
}
