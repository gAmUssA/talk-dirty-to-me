import AVFoundation
import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func firstLaunchRequiresExplicitCompletionAndReplayPreservesChoices() throws {
    let domain = "setup-launch-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let preferences = PreferencesController(store: store)
    let navigation = SettingsNavigation()
    var closes = 0
    navigation.closeWindow = { closes += 1 }
    #expect(preferences.launchPage == .setup)
    #expect(SetupStep.welcome.previous == nil)
    #expect(SetupStep.practice.next == nil)
    navigation.openGuide()
    #expect(navigation.page == .setup)
    #expect(navigation.step == .welcome)
    for step in SetupStep.allCases.dropFirst() {
        #expect(navigation.step.next == step)
        #expect(step.previous == navigation.step)
        navigation.move(to: step)
    }
    preferences.binding(\.speech).wrappedValue = .whisper
    preferences.binding(\.language).wrappedValue = .russian
    preferences.binding(\.shortcut).wrappedValue = .commandShiftD
    navigation.inspect(.storage)
    #expect(navigation.returnToGuide)
    #expect(navigation.page == .storage)
    navigation.openGuide()
    #expect(!navigation.returnToGuide)
    #expect(navigation.step == .practice)
    #expect(PreferencesController(store: store).launchPage == .setup)
    navigation.complete(preferences)
    #expect(closes == 1)
    #expect(preferences.launchPage == nil)
    #expect(try store.load().onboardingComplete)
    #expect(PreferencesController(store: store).launchPage == nil)
    navigation.openGuide()
    #expect(navigation.step == .welcome)
    navigation.complete(preferences)
    #expect(closes == 2)
    let saved = try store.load()
    #expect(saved.speech == .whisper)
    #expect(saved.language == .russian)
    #expect(saved.shortcut == .commandShiftD)
    #expect(saved.onboardingComplete)
    preferences.issue = "Check shortcut"
    #expect(preferences.launchPage == .overview)
}

@MainActor @Test func skipIsExplicitAndFailedSavesKeepTheGuideOpen() throws {
    let domain = "setup-skip-tests-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let preferences = PreferencesController(store: store)
    let navigation = SettingsNavigation()
    var closed = false
    navigation.closeWindow = { closed = true }
    navigation.openGuide()
    preferences.didChange = { _, _ in throw DictationError.busy }
    navigation.complete(preferences)
    #expect(!closed)
    #expect(navigation.page == .setup)
    #expect(preferences.issue != nil)
    #expect(!preferences.value.onboardingComplete)
    preferences.didChange = nil
    navigation.complete(preferences)
    #expect(closed)
    #expect(try store.load().onboardingComplete)
    let key = try #require(defaults.persistentDomain(forName: domain)?.keys.first)
    defaults.set("corrupt", forKey: key)
    let incompatible = PreferencesController(store: store)
    #expect(incompatible.launchPage == .overview)
    navigation.openGuide()
    closed = false
    navigation.complete(incompatible)
    #expect(!closed)
    #expect(defaults.string(forKey: key) == "corrupt")
    incompatible.reset()
    #expect(incompatible.launchPage == .setup)
}

@MainActor @Test func practiceCannotCaptureAnEditorOrReplaceWaitingText() {
    var output = DictationOutput()
    let request = UUID()
    let stale = UUID()
    var captures = 0
    _ = output.feedback(for: Transcript("unsent editor text"), outcome: .accessRequired)
    let started = output.start(request, practice: true) {
        captures += 1
        return .secure
    }
    #expect(started)
    #expect(output.practicing)
    #expect(captures == 0)
    let second = output.start(stale, practice: false) {
        captures += 1
        return .manual
    }
    #expect(!second)
    #expect(captures == 0)
    output.end(stale, display: .message("stale"))
    #expect(output.practicing)
    let result = Transcript("Проверь SwiftUI", notice: "notice")
    let late = output.receive(result, for: stale)
    #expect(late == nil)
    #expect(output.sample == nil)
    let target = output.receive(result, for: request)
    #expect(target == nil)
    output.end(request, display: .hidden)
    #expect(output.sample == result)
    #expect(!output.practicing)
    #expect(output.issue == nil)
    #expect(output.pending == "unsent editor text")
    output.clearSample()
    #expect(output.sample == nil)
    let afterCancellation = output.receive(result, for: request)
    #expect(afterCancellation == nil)
    #expect(output.sample == nil)
}

@MainActor @Test func cancelledPracticeDropsLateResultsAndErrorsStayLocal() {
    let request = UUID()
    var output = DictationOutput()
    let started = output.start(request, practice: true) { .manual }
    #expect(started)
    output.end(request, display: .hidden)
    let next = UUID()
    let restarted = output.start(next, practice: true) { .manual }
    #expect(restarted)
    let late = output.receive(Transcript("late"), for: request)
    #expect(late == nil)
    #expect(output.sample == nil)
    output.end(next, display: .message("No speech"))
    #expect(output.issue == "No speech")
    #expect(output.pending == nil)
    output.clearSample()
    #expect(output.issue == nil)
    let refused = output.start(UUID(), practice: false) { .secure }
    #expect(!refused)
    let editor = UUID()
    let accepted = output.start(editor, practice: false) { .manual }
    #expect(accepted)
    #expect(!output.practicing)
    let target = output.receive(Transcript("editor"), for: editor)
    guard case .manual = target else {
        Issue.record("Missing editor destination")
        return
    }
    #expect(output.sample == nil)
    output.end(editor, display: .message("Editor issue"))
    #expect(output.issue == nil)
}

@Test func practiceExplainsEachRequirementWithAnActionableStep() {
    func requirement(
        transfer: Bool = false, ready: Bool = true, warming: Bool = false,
        allowed: Bool = true, input: Bool = true
    ) -> PracticeRequirement? {
        PracticeRequirement.check(
            transferring: transfer, ready: ready, warming: warming, allowed: allowed, inputFound: input)
    }
    #expect(requirement() == nil)
    #expect(requirement(transfer: true) == .transfer)
    #expect(requirement(ready: false, allowed: false) == .speech)
    #expect(requirement(warming: true) == .loading)
    #expect(requirement(allowed: false, input: false) == .microphone)
    #expect(requirement(input: false) == .input)
    for step in [PracticeRequirement.transfer, .speech, .loading] {
        #expect(step.step == .speech)
        #expect(!step.message.isEmpty)
    }
    for step in [PracticeRequirement.microphone, .input] {
        #expect(step.step == .access)
        #expect(!step.message.isEmpty)
    }
    #expect(AVAuthorizationStatus.denied.microphoneHint.contains("Privacy"))
    #expect(AVAuthorizationStatus.restricted.microphoneHint.contains("restricted"))
    #expect(AVAuthorizationStatus.authorized.microphoneHint.contains("shortcut"))
    #expect(AVAuthorizationStatus.notDetermined.microphoneHint.contains("Allow"))
}

@Test func previewsExplainActualLanguageChoicesAndCleanupFallbacks() {
    var settings = Preferences()
    #expect(settings.shortcutHint.contains("Press"))
    settings.holdToTalk = true
    #expect(settings.shortcutHint.contains("Release"))
    for model in SpeechEngine.allCases {
        #expect(!model.setupHint.isEmpty)
        for language in model.languages {
            #expect(!language.exampleLabel.isEmpty)
            #expect(language.example.split(separator: " ").count > 1)
        }
    }
    #expect(SpeechLanguage.automatic.example.contains("pull request"))
    #expect(SpeechLanguage.automatic.example.contains("Проверь"))
    func preview(apple: Bool = false, qwen: Bool = false) -> String {
        StyleExample(settings, appleReady: apple, qwenReady: qwen).preview
    }
    #expect(preview() == "Um, send the update to the team.")
    settings.style = .verbatim
    #expect(preview(qwen: true) == StyleExample.spoken)
    settings.style = .clean
    #expect(preview() == StyleExample.spoken)
    #expect(preview(apple: true) == "Send the update to the team.")
    #expect(preview(qwen: true) == "Send the update to the team.")
    settings.fallbackToQwen = false
    #expect(preview(qwen: true) == StyleExample.spoken)
    settings.text = .none
    #expect(preview(apple: true, qwen: true) == StyleExample.spoken)
    settings.text = .qwen
    #expect(preview(apple: true) == StyleExample.spoken)
    #expect(preview(qwen: true) == "Send the update to the team.")
}
