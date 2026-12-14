import Foundation
import Testing

@testable import DictationKit

@Test func lateCallbacksCannotDeliverAcrossSessions() throws {
    var state = DictationSession()
    var preferences = Preferences()
    let firstRequest = state.begin(preferences)
    let first = try #require(firstRequest)
    let duplicate = state.begin(preferences)
    #expect(duplicate == nil)
    let started = state.ready(first)
    #expect(started)
    let stopped = state.stop()
    #expect(stopped)
    let stoppedTwice = state.stop()
    #expect(!stoppedTwice)
    state.cancel()
    preferences.style = .verbatim
    let nextRequest = state.begin(preferences)
    let next = try #require(nextRequest)
    let lateStart = state.ready(first)
    #expect(!lateStart)
    let lateFinish = state.end(first)
    #expect(!lateFinish)
    #expect(state.phase == .preparing)
    #expect(state.preferences.style == .verbatim)
    let startedNext = state.ready(next)
    #expect(startedNext)
    #expect(state.phase == .recording)
    let finishedNext = state.end(next)
    #expect(finishedNext)
    #expect(state.phase == .idle)
}

@Test func earlyKeyReleaseDoesNotLeaveMicrophoneOn() throws {
    var state = DictationSession()
    let pending = state.begin(Preferences())
    let key = try #require(pending)
    let stoppedEarly = state.stop()
    #expect(!stoppedEarly)
    let becameReady = state.ready(key)
    #expect(becameReady)
    #expect(state.phase == .processing)
    let resumed = state.ready(key)
    #expect(!resumed)
    state.cancel()
    let stoppedIdle = state.stop()
    #expect(!stoppedIdle)
    #expect(state.phase == .idle)
}

@Test func validAudioIsFiniteBoundedAndNotSilent() throws {
    #expect(throws: DictationError.invalidAudio) { try AudioClip(samples: []) }
    #expect(throws: DictationError.invalidAudio) { try AudioClip(samples: [0.3, .nan]) }
    #expect(throws: DictationError.silence) { try AudioClip(samples: [0, 0.00001]) }
    #expect(throws: DictationError.tooLong) { try AudioClip(samples: Array(repeating: 1, count: 960_001)) }
    let clip = try AudioClip(samples: Array(repeating: 0.3, count: 16_000))
    #expect(clip.duration == 1)
}

@Test func preferenceVersionAndDefaults() throws {
    let domain = "dictation-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    var prefs = try store.load()
    #expect(prefs.speech == .qwen17)
    #expect(prefs.style == .natural)
    #expect(prefs.shortcut == .optionSpace)
    prefs.holdToTalk = true
    prefs.microphone = "test-mic"
    try store.save(prefs)
    #expect(try store.load() == prefs)
    let data = try #require(defaults.data(forKey: PreferenceStore.key))
    var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    json["version"] = 42
    defaults.set(try JSONSerialization.data(withJSONObject: json), forKey: PreferenceStore.key)
    #expect(throws: PreferenceStore.ReadError.self) { try store.load() }
    defaults.set("invalid", forKey: PreferenceStore.key)
    #expect(throws: PreferenceStore.ReadError.self) { try store.load() }
}

@Test func languageSelectionFollowsTheDecoder() throws {
    var settings = Preferences()
    #expect(SpeechRequest(settings).language == .automatic)
    #expect(SpeechRequest(settings).decoding == .phrases)
    settings.language = .russian
    let russian = SpeechRequest(settings)
    #expect(russian.language.code == "ru")
    #expect(russian.decoding == .continuous)
    settings.speech = .parakeet
    settings.language = .english
    #expect(settings.language == .automatic)
    settings.speech = .appleEnglish
    #expect(settings.language.code == "en")
    settings.speech = .appleRussian
    #expect(settings.language == .russian)
    settings.speech = .whisper
    #expect(settings.language == .russian)
    let roundTrip = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(settings))
    #expect(settings == roundTrip)
    settings.language = .automatic
    settings.splitAtPauses = false
    #expect(settings.language.code == nil)
    #expect(SpeechRequest(settings).decoding == .continuous)
    #expect(russian.language == .russian)
}

@Test func delayedPasteFeedbackExpiresOnNewInputOrDiscard() throws {
    var session = DictationSession()
    let firstRequest = session.begin(Preferences())
    let first = try #require(firstRequest)
    #expect(session.lastFinished == nil)
    let finishedFirst = session.end(first)
    #expect(finishedFirst)
    #expect(session.lastFinished == first)
    let nextRequest = session.begin(Preferences())
    let next = try #require(nextRequest)
    #expect(session.lastFinished == nil)
    let stale = session.end(first)
    #expect(!stale)
    let finishedNext = session.end(next)
    #expect(finishedNext)
    #expect(session.lastFinished == next)
    session.cancel()
    #expect(session.lastFinished == nil)
}
