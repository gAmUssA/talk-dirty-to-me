import DictationKit
import SwiftUI

extension DictationProfile {
    var summary: String {
        let hint = language == .automatic ? "Auto" : language.name
        let model = speech.languages.count > 1 ? "\(speech.name) · \(hint)" : speech.name
        return "\(model) · \(style.name)"
    }

    @MainActor func unavailable(in library: ModelLibrary) -> String {
        "\(speech.name) · \(library.readiness(speech))"
    }
}

extension PreferencesController {
    func saveProfile(named name: String) -> Bool {
        guard !needsReset else { return false }
        do {
            let profile = try DictationProfile(name: name, settings: value)
            let list = try DictationProfiles((value.profiles?.entries ?? []) + [profile])
            set(\.profiles, list)
            return issue == nil && value.activeProfile == profile
        } catch {
            issue = error.localizedDescription
            return false
        }
    }

}

extension ModelLibrary {
    func refreshForProfile(_ speech: SpeechEngine) async {
        if speech.model == nil {
            await refreshApple()
        } else {
            await refreshLocal()
        }
    }

    func recordingIssue(for speech: SpeechEngine, assigned: Bool = false) -> String? {
        if modifying { return "Wait for the model transfer to finish." }
        if speech.model != nil, pendingDrive != nil {
            return "Choose Check Drive in Setup Guide → Speech to find your models."
        }
        guard ready(speech), engines != nil else {
            if assigned {
                return "App profile needs \(speech.name). Check Storage or pause app profiles."
            }
            return "\(speech.name) needs attention. Check Settings → Storage."
        }
        return nil
    }
}

extension DictationCoordinator {
    enum Selection { case selected, needsModel, unavailable }

    func selectProfile(_ profile: DictationProfile) async -> Selection {
        let before = preferences.value
        guard !busy, !library.modifying, !preferences.needsReset,
            before.profiles?.entries.contains(profile) == true
        else { return .unavailable }
        await library.refreshForProfile(profile.speech)
        guard !busy, !library.modifying, !Task.isCancelled, preferences.value == before,
            library.engines != nil
        else { return .unavailable }
        guard library.ready(profile.speech) else {
            preferences.issue = "\(profile.unavailable(in: library)). Your settings are unchanged."
            return .needsModel
        }
        return preferences.useProfile(profile) ? .selected : .unavailable
    }
}

struct ProfileSettings: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    @State private var name = ""
    @State private var removing: DictationProfile?
    @State private var selecting = false

    private var preferences: PreferencesController { coordinator.preferences }
    private var settings: Preferences { preferences.value }
    private var library: ModelLibrary { coordinator.library }

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(
                title: "Profiles",
                text: "Save a model, language and style. Assign an app or switch from the waveform menu.")
            Form {
                Section(settings.usesAppProfiles ? "Default settings" : "Current settings") {
                    setting("Speech model", settings.speech.name)
                    setting("Language", settings.speechLanguageLabel)
                    setting("Style", settings.style.name)
                    HStack {
                        if let active = settings.activeProfile {
                            Label(active.name, systemImage: "checkmark.circle.fill").fontWeight(.medium)
                        }
                        Spacer()
                        Button("Change Settings…") { navigation.page = .models }
                            .accessibilityIdentifier("profiles.change")
                    }
                    if settings.activeProfile == nil { saveControls }
                }
                if let list = settings.profiles {
                    if let rules = settings.appProfiles {
                        AppProfileSettings(preferences: preferences, rules: rules, profiles: list)
                    }
                    Section("Saved profiles · \(list.entries.count) of \(DictationProfiles.limit)") {
                        ForEach(list.entries) { profile in row(profile) }
                    }
                } else {
                    Section {
                        Label("Try Verbatim for a terminal and Natural for chat.", systemImage: "lightbulb")
                            .foregroundStyle(GuideColor.detail)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .formStyle(.grouped)
            .disabled(selecting)
        }
        .confirmationDialog(
            "Remove this saved profile?",
            isPresented: Binding(
                get: { removing != nil }, set: { if !$0 { removing = nil } }
            ), titleVisibility: .visible, presenting: removing
        ) { profile in
            Button("Remove Profile", role: .destructive) { preferences.removeProfile(profile) }
            Button("Cancel", role: .cancel) {}
        } message: { profile in
            Text(
                "Removing “\(profile.name)” also clears its app assignments. Settings and downloads stay in place.")
        }
    }

    private func setting(_ label: LocalizedStringKey, _ value: String) -> some View {
        LabeledContent(label) {
            Text(value).foregroundStyle(GuideColor.detail)
        }
    }

    private var saveControls: some View {
        HStack {
            TextField("Profile name", text: $name, prompt: Text("Name this profile"))
                .labelsHidden()
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("profiles.name")
                .onSubmit(save)
            Button("Save Profile", action: save)
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("profiles.save")
                .disabled(name.isEmpty)
        }
    }

    private func save() {
        guard !name.isEmpty else { return }
        if preferences.saveProfile(named: name) { name = "" }
    }

    private func row(_ profile: DictationProfile) -> some View {
        let ready = library.ready(profile.speech)
        let active = settings.activeProfile == profile
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(profile.name).fontWeight(.medium)
                Text(profile.summary).font(.callout).foregroundStyle(GuideColor.detail)
                if !ready {
                    Text(library.readiness(profile.speech)).font(.callout).foregroundStyle(GuideColor.detail)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button("Assign App…") { AppProfilePicker.assign(profile, using: preferences) }
                .accessibilityLabel("Assign an app to \(profile.name)")
                .accessibilityIdentifier("profiles.assign.\(profile.name)")
            if !ready {
                Button("Manage…") { navigation.page = .storage }
                    .accessibilityIdentifier("profiles.storage")
            } else if active && !settings.usesAppProfiles {
                Image(systemName: "checkmark").accessibilityLabel("Selected")
            } else {
                Button(settings.usesAppProfiles ? "Use for All" : "Use") {
                    selecting = true
                    Task {
                        defer { selecting = false }
                        if await coordinator.selectProfile(profile) == .needsModel { navigation.page = .storage }
                    }
                }
                .accessibilityLabel("Use \(profile.name)")
                .accessibilityIdentifier("profiles.use")
            }
            Button(role: .destructive) {
                removing = profile
            } label: {
                Image(systemName: "trash")
            }
            .accessibilityLabel("Remove \(profile.name)")
        }
    }
}
