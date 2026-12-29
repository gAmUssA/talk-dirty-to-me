import AppKit
import Testing

@testable import DictationKit

private let editorID = "com.example.Editor"
private let chatID = "org.example.chat-2"

@MainActor @Test func assignedEditorRejectsAnotherEmptyFieldInTheSameWindow() async throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let original = NSTextView(frame: fixture.bounds)
    let other = NSTextView(frame: fixture.bounds)
    fixture.focus(original)
    let service = fixture.service
    let destination = service.capture()
    try #require(destination.field == .textArea)
    try #require(await service.confirmsAssignedEditor(destination))
    let generation = fixture.board.changeCount
    fixture.focus(other)
    try #require(service.capture().field == .textArea)
    try #require(original.selectedRange() == other.selectedRange())
    #expect(await !service.confirmsAssignedEditor(destination))
    let receipt = await service.deliverWithReceipt("Test", to: destination, allowPaste: true) { _ in
        Issue.record("The replacement field must never receive a paste")
    }
    #expect(receipt == DeliveryReceipt(.copy(.editor(.changed))))
    #expect(original.string.isEmpty && other.string.isEmpty)
    #expect(fixture.board.changeCount == generation)
}

@MainActor @Test func assignedEditorMustStillMatchWhenPreparationFinishes() async {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let service = session.service
    let generation = session.board.changeCount
    let initial = session.focus(location: 0)
    let editor = initial.destination
    let alternatives: [PasteSession.Focus] = [
        .unavailable(.focus), .secure, .unverifiedSecureInput(.signalChanged),
        session.focus(location: 1), session.focus(container: session.pane, location: 0),
        session.focus(location: 0, pid: .max)
    ]
    for changed in alternatives {
        session.onRead = { _ in changed }
        #expect(await !service.confirmsAssignedEditor(editor))
    }
    session.onRead = { _ in initial }
    #expect(await service.confirmsAssignedEditor(editor))
    #expect(await !service.confirmsAssignedEditor(.manual))
    #expect(await !service.confirmsAssignedEditor(.secure))
    let cancelled = Task { @MainActor in await service.confirmsAssignedEditor(editor) }
    cancelled.cancel()
    #expect(await !cancelled.value)
    #expect(session.board.changeCount == generation)
    #expect(session.events == 0)
}

private struct ProfileFixture {
    let coding: DictationProfile
    let chat: DictationProfile
    var settings: Preferences

    init() throws {
        var choices = Preferences()
        choices.speech = .gigaamDev10K
        choices.style = .verbatim
        coding = try DictationProfile(name: "Code", settings: choices)
        choices.speech = .gigaam
        choices.language = .english
        choices.style = .natural
        chat = try DictationProfile(name: "Чат", settings: choices)
        choices.profiles = try DictationProfiles([coding, chat])
        choices.speech = .whisper
        choices.language = .russian
        choices.style = .clean
        settings = choices
    }
}

@Test func appProfileAssignmentsMatchExactApplicationsAndRespectPause() throws {
    var fixture = try ProfileFixture()
    let original = fixture.settings
    fixture.settings.usesAppProfiles = true
    #expect(fixture.settings == original)
    try fixture.settings.assign(fixture.coding, to: editorID)
    try fixture.settings.assign(fixture.chat, to: chatID)
    #expect(fixture.settings.usesAppProfiles)
    #expect(fixture.settings.profile(for: editorID) == fixture.coding)
    #expect(fixture.settings.profile(for: chatID) == fixture.chat)
    for other in [nil, editorID.lowercased(), "Editor", editorID + ".Helper", " " + editorID] {
        #expect(fixture.settings.profile(for: other) == nil)
    }
    fixture.settings.usesAppProfiles = false
    #expect(fixture.settings.profile(for: editorID) == nil)
    try fixture.settings.assign(fixture.chat, to: editorID)
    #expect(!fixture.settings.usesAppProfiles)
    #expect(fixture.settings.appProfiles?.entries.count == 2)
    fixture.settings.usesAppProfiles = true
    #expect(fixture.settings.profile(for: editorID) == fixture.chat)
    try fixture.settings.assign(nil, to: editorID)
    #expect(fixture.settings.profile(for: editorID) == nil)
    #expect(fixture.settings.profile(for: chatID) == fixture.chat)
    try fixture.settings.assign(nil, to: chatID)
    #expect(fixture.settings == original)
}

@Test func appProfileAssignmentsRejectInvalidAppsStaleProfilesAndOverflow() throws {
    var fixture = try ProfileFixture()
    let saved = fixture.settings
    let stale = try DictationProfile(name: fixture.coding.name, settings: Preferences())
    #expect(throws: AppProfiles.Failure.missing) { try fixture.settings.assign(stale, to: editorID) }
    for invalid in [
        "", "Editor", "org..test", ".org.test", "org.test.", "id.name/path", "a.🎤", "a.b\n",
        "a.work app", "x." + String(repeating: "a", count: 254)
    ] {
        #expect(throws: AppProfiles.Failure.invalidApp) { try fixture.settings.assign(fixture.chat, to: invalid) }
    }
    #expect(fixture.settings == saved)
    try fixture.settings.assign(fixture.coding, to: editorID)
    #expect(throws: AppProfiles.Failure.invalidApp) {
        try fixture.settings.assign(fixture.coding, to: editorID.lowercased())
    }
    for number in 1..<AppProfiles.limit {
        try fixture.settings.assign(fixture.coding, to: "test.editor-\(number)")
    }
    #expect(throws: AppProfiles.Failure.limit) { try fixture.settings.assign(fixture.chat, to: chatID) }
    try fixture.settings.assign(fixture.chat, to: editorID)
    #expect(fixture.settings.appProfiles?.entries.count == AppProfiles.limit)
    #expect(fixture.settings.profile(for: editorID) == fixture.chat)
}

@Test func appProfileRemovalDropsAllAndOnlyAffectedAssignments() throws {
    var fixture = try ProfileFixture()
    try fixture.settings.assign(fixture.coding, to: editorID)
    try fixture.settings.assign(fixture.coding, to: "com.example.terminal")
    try fixture.settings.assign(fixture.chat, to: chatID)
    fixture.settings.usesAppProfiles = false
    try fixture.settings.removeProfile(fixture.coding)
    #expect(fixture.settings.appProfiles?.entries.map(\.bundleID) == [chatID])
    #expect(!fixture.settings.usesAppProfiles)
    #expect(throws: DictationProfiles.Failure.missing) { try fixture.settings.removeProfile(fixture.coding) }
    try fixture.settings.removeProfile(fixture.chat)
    #expect(fixture.settings.profiles == nil)
    #expect(fixture.settings.appProfiles == nil)
    #expect(fixture.settings.language == .russian)
    #expect(fixture.settings.speech == .whisper)
}

private struct ProfileStorage {
    let domain: String
    let defaults: UserDefaults
    var store: PreferenceStore { PreferenceStore(defaults) }

    init() throws {
        domain = "profile-app-\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: domain))
    }

    func close() { defaults.removePersistentDomain(forName: domain) }

    func record() throws -> [String: Any] {
        let data = try #require(defaults.data(forKey: PreferenceStore.key))
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func reject(_ record: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: record)
        defaults.set(data, forKey: PreferenceStore.key)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(defaults.data(forKey: PreferenceStore.key) == data)
    }
}

@Test(arguments: [7, 8, 9]) func appProfileSchemaFollowsTheRemainingSettings(previous: Int) throws {
    let storage = try ProfileStorage()
    defer { storage.close() }
    let fixture = try ProfileFixture()
    var settings = fixture.settings
    if previous == 7 { try settings.removeProfile(fixture.coding) }
    if previous == 9 { try settings.chooseChannel(2, for: "fixture") }
    try storage.store.save(settings)
    let original = try storage.store.load()
    #expect(original.appProfiles == nil)
    #expect(try storage.record()["schema_version"] as? Int == previous)
    try settings.assign(fixture.chat, to: chatID)
    settings.usesAppProfiles = false
    try storage.store.save(settings)
    var upgraded = try storage.record()
    #expect(upgraded["schema_version"] as? Int == 10)
    #expect(try storage.store.load() == settings)
    for revision in [7, 8, 9, 11] {
        upgraded["schema_version"] = revision
        try storage.reject(upgraded)
    }
    try settings.assign(nil, to: chatID)
    try storage.store.save(settings)
    #expect(try storage.store.load() == original)
    var restored = try storage.record()
    #expect(restored["schema_version"] as? Int == previous)
    restored["schema_version"] = 10
    try storage.reject(restored)
}

@Test func invalidAppProfileRecordsCannotBeLoadedOrWrittenOverSavedSettings() throws {
    let storage = try ProfileStorage()
    defer { storage.close() }
    var fixture = try ProfileFixture()
    try fixture.settings.assign(fixture.coding, to: editorID)
    try storage.store.save(fixture.settings)
    fixture.settings.profiles = try DictationProfiles([fixture.chat])
    #expect(throws: PreferenceStore.ReadError.incompatible) { try storage.store.save(fixture.settings) }
    #expect(try storage.store.load().profile(for: editorID) == fixture.coding)
    var record = try storage.record()
    let saved = try #require(record["preferences"] as? [String: Any])
    let rule = ["bundleID": editorID, "profile": fixture.coding.name]
    let invalid: [[String: Any]] = [
        ["enabled": true], ["entries": [rule]], ["enabled": true, "entries": []],
        ["enabled": false, "entries": [rule, rule]],
        ["enabled": true, "entries": [["bundleID": editorID, "profile": "missing"]]],
        ["enabled": true, "entries": [["bundleID": "/Users/foo", "profile": fixture.coding.name]]]
    ]
    for bad in invalid {
        var preferences = saved
        preferences["appProfiles"] = bad
        record["preferences"] = preferences
        try storage.reject(record)
    }
    var settings = saved
    settings["profiles"] = nil
    record["preferences"] = settings
    try storage.reject(record)
    settings = saved
    settings["microphoneChannels"] = ["fixture": 1]
    record["preferences"] = settings
    try storage.reject(record)
}

@Test func appProfileResolvesOnceBeforeRecordingAndNeverMutatesTheDefaults() throws {
    var fixture = try ProfileFixture()
    try fixture.settings.assign(fixture.coding, to: editorID)
    try fixture.settings.assign(fixture.chat, to: chatID)
    fixture.settings.microphone = "local"
    fixture.settings.autoPaste = false
    fixture.settings.shortcut = .controlOptionSpace
    fixture.settings.copyLast = .menuOnly
    fixture.settings.vocabulary = try Vocabulary([.init("Kubernetes")])
    let saved = fixture.settings
    var session = DictationSession()
    func start(_ settings: Preferences) -> UUID? { session.begin(settings) }
    func resolve(_ app: String?, request: UUID) -> Bool { session.resolveProfile(for: app, request: request) }
    let first = try #require(start(saved))
    #expect(!resolve(chatID, request: UUID()))
    #expect(resolve(editorID, request: first))
    #expect(!resolve(chatID, request: first))
    #expect(session.assignedProfile == fixture.coding)
    #expect(session.preferences == fixture.coding.applying(to: saved))
    #expect(session.preferences.language == .automatic)
    #expect(session.preferences.style == .verbatim)
    let ready = session.ready(first)
    #expect(ready)
    #expect(!resolve(chatID, request: first))
    let stopped = session.stop()
    #expect(stopped)
    #expect(session.preferences == fixture.coding.applying(to: saved))
    let finished = session.end(first)
    #expect(finished)
    #expect(session.assignedProfile == nil)
    let second = try #require(start(saved))
    #expect(!resolve(editorID, request: first))
    #expect(resolve(chatID, request: second))
    #expect(session.preferences.language == .english)
    #expect(session.preferences.style == .natural)
    session.cancel()
    let third = try #require(start(saved))
    #expect(resolve(nil, request: third))
    #expect(!resolve(editorID, request: third))
    #expect(session.assignedProfile == nil)
    #expect(session.preferences == saved)
    session.cancel()
    fixture.settings.usesAppProfiles = false
    let fourth = try #require(start(fixture.settings))
    #expect(resolve(chatID, request: fourth))
    #expect(session.preferences == fixture.settings)
}

@Test func appProfileWarmsTheResolvedSpeechModelOnlyDuringRecording() throws {
    var fixture = try ProfileFixture()
    try fixture.settings.assign(fixture.coding, to: editorID)
    var session = DictationSession()
    func start() -> UUID? { session.begin(fixture.settings) }
    let first = try #require(start())
    session.resolveProfile(for: editorID, request: first)
    #expect(session.profileWarmupSettings == nil)
    let ready = session.ready(first)
    try #require(ready)
    #expect(session.profileWarmupSettings == fixture.coding.applying(to: fixture.settings))
    let stopped = session.stop()
    try #require(stopped)
    #expect(session.profileWarmupSettings == nil)
    let finished = session.end(first)
    try #require(finished)
    let next = try #require(start())
    session.resolveProfile(for: chatID, request: next)
    let recording = session.ready(next)
    try #require(recording)
    #expect(session.assignedProfile == nil)
    #expect(session.profileWarmupSettings == fixture.settings)
    session.cancel()
    #expect(session.profileWarmupSettings == nil)
}

@Test func appProfileSkipsWarmupForPracticePausedRulesAppleSpeechAndEarlyStops() throws {
    var fixture = try ProfileFixture()
    try fixture.settings.assign(fixture.coding, to: editorID)
    func check(_ settings: Preferences, resolve: Bool = true, stopEarly: Bool = false) throws {
        var session = DictationSession()
        let request = session.begin(settings)
        let id = try #require(request)
        if resolve { session.resolveProfile(for: chatID, request: id) }
        if stopEarly {
            let stopped = session.stop()
            #expect(!stopped)
        }
        let ready = session.ready(id)
        try #require(ready)
        #expect(session.phase == (stopEarly ? .processing : .recording))
        #expect(session.profileWarmupSettings == nil)
    }
    try check(fixture.settings, resolve: false)
    try check(fixture.settings, stopEarly: true)
    fixture.settings.usesAppProfiles = false
    try check(fixture.settings)
    fixture.settings.usesAppProfiles = true
    fixture.settings.speech = .appleEnglish
    try check(fixture.settings)
}

@MainActor @Test func appProfileCannotFollowTheApplicationBehindSpotlightOrAChangedTarget() throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    session.host = .spotlight
    let destination = session.service.capture()
    #expect(destination.profileBundleID == "com.apple.Spotlight")
    #expect(destination.checkingApplication(unchanged: false).profileBundleID == nil)
    for other in [TextInsertionService.Destination.secure, .unverifiedSecureInput, .manual, .unavailable(.focus)] {
        #expect(other.profileBundleID == nil)
    }
    session.host = .editor
    let gone = session.focus(location: 0, pid: .max).destination
    #expect(gone.profileBundleID == nil)
}
