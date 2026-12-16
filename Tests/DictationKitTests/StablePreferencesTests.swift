import Foundation
import Testing

@testable import DictationKit

@Test func onlyStableCanImportThePreviewDomain() {
    #expect(PreferenceStore.previewDomain(for: "io.gamov.TalkDirtyToMe") == "com.gamov.TalkDirtyToMe")
    #expect(PreferenceStore.previewDomain(for: "com.gamov.TalkDirtyToMe") == nil)
    #expect(PreferenceStore.previewDomain(for: "io.gamov.Other") == nil)
    #expect(PreferenceStore.previewDomain(for: nil) == nil)
}

@Test func stableCopiesOnlyValidatedPreferencesOnceAndNeverChangesPreview() throws {
    let app = "stable-\(UUID().uuidString)"
    let preview = "preview-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: app))
    let source = try #require(UserDefaults(suiteName: preview))
    defer {
        defaults.removePersistentDomain(forName: app)
        defaults.removePersistentDomain(forName: preview)
    }
    let store = PreferenceStore(defaults, previewDomain: preview)
    #expect(try store.load() == Preferences())
    var settings = Preferences()
    settings.speech = .gigaam
    settings.shortcut = .optionShiftD
    settings.onboardingComplete = true
    try PreferenceStore(source).save(settings)
    source.set(true, forKey: "SUEnableAutomaticChecks")
    let key = PreferenceStore.key
    let original = try #require(source.data(forKey: key))
    #expect(try PreferenceStore(defaults).load() == Preferences())
    #expect(try store.load() == settings)
    #expect(defaults.persistentDomain(forName: app)?.count == 1)
    #expect(try PreferenceStore(defaults).load() == settings)
    #expect(original == source.data(forKey: key))
    try PreferenceStore(source).save(Preferences())
    #expect(try store.load() == settings)
    defaults.set(Data([0]), forKey: key)
    #expect(throws: (any Error).self) { try store.load() }
    #expect(defaults.data(forKey: key) == Data([0]))
}

@Test func stableRefusesCorruptPreviewAndUpgradesLegacyInItsOwnDomain() throws {
    let app = "stable-\(UUID().uuidString)"
    let preview = "preview-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: app))
    defer {
        defaults.removePersistentDomain(forName: app)
        defaults.removePersistentDomain(forName: preview)
    }
    let store = PreferenceStore(defaults, previewDomain: preview)
    let key = PreferenceStore.key
    var settings = Preferences()
    settings.style = .verbatim
    let encoded = try JSONSerialization.jsonObject(with: JSONEncoder().encode(settings))
    let future = try JSONSerialization.data(
        withJSONObject: ["version": 1, "schema_version": 999, "preferences": encoded])
    for invalid: Any in [false, Data([1]), future] {
        defaults.setPersistentDomain([key: invalid], forName: preview)
        #expect(throws: (any Error).self) { try store.load() }
        #expect(defaults.object(forKey: key) == nil)
    }
    let original = try JSONSerialization.data(withJSONObject: ["version": 1, "preferences": encoded])
    defaults.setPersistentDomain([key: original], forName: preview)
    #expect(try store.load() == settings)
    #expect(defaults.persistentDomain(forName: preview)?[key] as? Data == original)
    let saved = try #require(defaults.data(forKey: key))
    let record = try #require(JSONSerialization.jsonObject(with: saved) as? [String: Any])
    #expect(record["schema_version"] as? Int == 3)
}
