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

    func removeProfile(_ profile: DictationProfile) {
        guard let list = value.profiles?.entries, list.contains(profile) else {
            issue = DictationProfiles.Failure.missing.localizedDescription
            return
        }
        do {
            let other = list.filter { $0 != profile }
            try set(\.profiles, other.isEmpty ? nil : DictationProfiles(other))
        } catch { issue = error.localizedDescription }
    }
}

extension DictationCoordinator {
    enum Selection { case selected, needsModel, unavailable }

    func selectProfile(_ profile: DictationProfile) async -> Selection {
        let before = preferences.value
        guard !busy, !library.modifying, !preferences.needsReset,
            before.profiles?.entries.contains(profile) == true
        else { return .unavailable }
        if profile.speech.model == nil {
            await library.refreshApple()
        } else {
            await library.refreshLocal()
        }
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
                text: "Save a speech model, language and style together. Switch from the waveform menu.")
            Form {
                Section("Current settings") {
                    LabeledContent("Speech model", value: settings.speech.name)
                    LabeledContent("Language", value: language)
                    LabeledContent("Style", value: settings.style.name)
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
                    Section("Saved profiles · \(list.entries.count) of \(DictationProfiles.limit)") {
                        ForEach(list.entries) { profile in row(profile) }
                    }
                } else {
                    Section {
                        Label("Try Verbatim for a terminal and Natural for chat.", systemImage: "lightbulb")
                            .foregroundStyle(.secondary)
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
            Text("Removing “\(profile.name)” leaves your current settings and downloads in place.")
        }
    }

    private var language: String {
        if settings.speech == .gigaam && settings.language == .automatic { return "Multilingual" }
        if settings.speech == .parakeet { return "Automatic" }
        return settings.language.name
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
                Text(profile.summary).font(.callout).foregroundStyle(.secondary)
                if !ready {
                    Text(library.readiness(profile.speech)).font(.callout).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if !ready {
                Button("Manage…") { navigation.page = .storage }
                    .accessibilityIdentifier("profiles.storage")
            } else if active {
                Image(systemName: "checkmark").accessibilityLabel("Selected")
            } else {
                Button("Use") {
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
