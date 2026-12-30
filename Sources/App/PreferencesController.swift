import AppKit
import DictationKit
import Observation
import ServiceManagement
import SwiftUI

@Observable @MainActor
final class PreferencesController {
    private let store: PreferenceStore
    private(set) var value = Preferences()
    private(set) var needsReset = false
    private(set) var login = SMAppService.mainApp.status == .enabled
    private(set) var inputs: [InputDevice] = []
    let inputCheck = InputCheck()
    private(set) var microphonePermission = Microphone.permission
    var allowsRecording: Bool { microphonePermission == .authorized }
    var inputAvailable: Bool { inputs.contains { value.microphone == nil || $0.id == value.microphone } }
    private(set) var allowsInsertion: Bool
    private let checkInsertion: () -> Bool
    @ObservationIgnored var didGrantInsertion: (() -> Void)?
    var issue: String?
    @ObservationIgnored var didChange: ((Preferences, Preferences) throws -> Void)?

    init(
        store: PreferenceStore = PreferenceStore(),
        checkInsertion: @escaping () -> Bool = { TextInsertionService.authorized }
    ) {
        self.store = store
        self.checkInsertion = checkInsertion
        allowsInsertion = checkInsertion()
        do { value = try store.load() } catch {
            needsReset = true
            issue = "Your previous settings could not be read. Reset them to save new preferences."
        }
    }

    func binding<Value>(_ key: WritableKeyPath<Preferences, Value>) -> Binding<Value> {
        Binding(get: { self.value[keyPath: key] }, set: { self.set(key, $0) })
    }

    func set<Value>(_ key: WritableKeyPath<Preferences, Value>, _ replacement: Value) {
        guard !needsReset else { return }
        var next = value
        next[keyPath: key] = replacement
        save(next)
    }

    func reset() {
        save(Preferences())
    }

    func chooseChannel(_ number: Int, for uid: String) {
        guard !needsReset else { return }
        var next = value
        do {
            try next.chooseChannel(number, for: uid)
            save(next)
        } catch { issue = error.localizedDescription }
    }

    @discardableResult
    func selectBilingualSpeech() -> Bool {
        selectSpeech(.gigaam, language: .automatic)
    }

    func selectUkrainianSpeech() -> Bool {
        selectSpeech(.whisper, language: .ukrainian)
    }

    private func selectSpeech(_ engine: SpeechEngine, language: SpeechLanguage) -> Bool {
        guard !needsReset, engine.languages.contains(language) else { return false }
        var next = value
        next.speech = engine
        next.language = language
        save(next)
        return issue == nil && value == next
    }

    func useProfile(_ profile: DictationProfile) -> Bool {
        guard !needsReset else { return false }
        guard value.profiles?.entries.contains(profile) == true else {
            issue = DictationProfiles.Failure.missing.localizedDescription
            return false
        }
        var next = profile.applying(to: value)
        next.usesAppProfiles = false
        save(next)
        return issue == nil && value == next
    }

    @discardableResult
    func assign(_ profile: DictationProfile?, to bundleID: String) -> Bool {
        guard !needsReset else { return false }
        var next = value
        do {
            try next.assign(profile, to: bundleID)
            save(next)
            return issue == nil && value == next
        } catch {
            issue = error.localizedDescription
            return false
        }
    }

    func removeProfile(_ profile: DictationProfile) {
        guard !needsReset else { return }
        var next = value
        do {
            try next.removeProfile(profile)
            save(next)
        } catch { issue = error.localizedDescription }
    }

    private func save(_ next: Preferences) {
        do {
            try didChange?(value, next)
            try store.save(next)
            value = next
            needsReset = false
            issue = nil
        } catch { issue = error.localizedDescription }
    }

    func refresh() {
        microphonePermission = Microphone.permission
        refreshInsertion()
        inputs = allowsRecording ? InputDevice.devices() : []
        login = SMAppService.mainApp.status == .enabled
    }

    func requestMicrophone() {
        if Microphone.permission == .notDetermined {
            Task {
                _ = await Microphone.authorize()
                refresh()
            }
        } else {
            openPrivacy("Microphone")
        }
    }

    func refreshInsertion() {
        allowsInsertion = checkInsertion()
        if allowsInsertion { didGrantInsertion?() }
    }

    func waitForInsertionAccess() async {
        refreshInsertion()
        for _ in 0..<120 {
            guard !allowsInsertion, !Task.isCancelled else { return }
            do {
                try await Task.sleep(for: .seconds(1))
            } catch is CancellationError {
                return
            } catch {
                issue = "Couldn’t refresh typing access. Choose Check Again in Privacy."
                return
            }
            guard !Task.isCancelled else { return }
            refreshInsertion()
        }
    }

    func requestInsertion() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshInsertion()
    }

    func revealApp() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    func openPrivacy(_ pane: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)"),
            NSWorkspace.shared.open(url)
        else {
            let name = pane == "Accessibility" ? TypingAccess.pane : pane
            issue = "Open System Settings → Privacy & Security → \(name)."
            return
        }
    }

    func setLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
            refresh()
        } catch { issue = error.localizedDescription }
    }
}
