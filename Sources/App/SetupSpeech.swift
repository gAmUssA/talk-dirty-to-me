import DictationKit
import SwiftUI

extension SpeechEngine {
    var setupHint: String {
        switch self {
        case .gigaam: "Supports 21 languages. Recommended for mixing English and Russian."
        case .tinyASR:
            "Automatic picks one language per recording. Choose English, Russian or Ukrainian for short phrases."
        case .gigaamDev:
            "Try “Проверь Claude Code и GitHub Actions.” Switch to Multilingual v2 for everyday Russian."
        case .gigaamDev10K:
            "Try less common package names in Russian prompts. Everyday words can turn into English names."
        case .qwen17: "Try short phrases with a pause when you switch languages."
        case .qwen06: "A smaller download for short, everyday messages."
        case .parakeet: "Fast multilingual dictation with automatic language detection."
        case .whisper: "Use English, Russian or Ukrainian. Choose Automatic for other languages."
        case .appleEnglish: "English only. macOS manages the speech files."
        case .appleRussian: "Russian only. Availability depends on your Mac and OS version."
        }
    }
}

extension Preferences {
    var recommendsGigaAM: Bool {
        speech != .gigaam && speech != .tinyASR
            && !(speech == .whisper && (language == .ukrainian || language == .keyboard))
    }

    var keyboardGuidance: String {
        let options =
            speech.languages.contains(.ukrainian) ? "English, Russian and Ukrainian" : "English and Russian"
        return "Follows \(options) keyboards at the start of dictation. Other layouts use Auto. "
            + "Pick a language on the recording bar to override it once."
    }

    var speechLanguageLabel: String {
        switch speech {
        case .gigaam where language == .automatic: "Multilingual"
        case .gigaamDev, .gigaamDev10K: "Russian + English"
        case .parakeet: "Automatic"
        default: language.name
        }
    }
}

struct SetupSpeech: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var library: ModelLibrary { coordinator.library }
    private var preferences: PreferencesController { coordinator.preferences }
    private var settings: Preferences { preferences.value }
    private var speech: SpeechEngine { settings.speech }
    private var locked: Bool { coordinator.busy || library.modifying }

    var body: some View {
        VStack(spacing: 12) {
            GuideTitle(
                title: "Choose how your Mac listens",
                subtitle: "A speech model turns your voice into text. You can switch models anytime.")
            VStack(alignment: .leading, spacing: 10) {
                if settings.recommendsGigaAM {
                    GigaAMRecommendation(preferences: preferences).disabled(locked)
                    Divider()
                }
                SpeechModelPicker(engine: speech, navigation: navigation)
                    .disabled(locked || preferences.needsReset)
                Text(speech.setupHint)
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
                Divider()
                availability
                if speech.model != nil {
                    if let drive = library.pendingDrive {
                        Text("macOS may ask for access to \(drive) so the app can read your models.")
                            .foregroundStyle(GuideColor.detail)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack {
                        Label(library.path, systemImage: "folder")
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(library.path)
                        Spacer()
                        Button("Choose Folder…") { library.selectFolder(preferences: settings) }
                            .disabled(locked)
                    }
                    .font(.callout)
                }
            }
            .guideInset(vertical: 14)
            VStack(alignment: .leading, spacing: 10) {
                if speech == .gigaam {
                    GigaAMLanguageHint(preferences: preferences)
                } else if speech.languages.count > 1 {
                    SpokenLanguagePicker(preferences: preferences, languages: speech.languages)
                        .accessibilityIdentifier("setup.language")
                } else if speech.model?.gigaAMVariant == .bilingualV4 {
                    HStack {
                        Text("Languages")
                        Spacer()
                        Text(settings.speechLanguageLabel).foregroundStyle(GuideColor.detail)
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    LabeledContent("Language", value: settings.speechLanguageLabel)
                }
                if speech.supportsPauseDetection && settings.language == .automatic {
                    Toggle("Detect language again after each pause", isOn: preferences.binding(\.splitAtPauses))
                }
            }
            .disabled(locked)
            .guideInset(vertical: 14)
        }
    }

    @ViewBuilder private var availability: some View {
        if library.download != nil || library.appleTransfer != nil {
            ActiveTransfer(library: library, pauseID: "setup.pauseDownload")
        } else {
            HStack(spacing: 12) {
                let ready = library.ready(speech)
                StatusLabel(
                    title: ready && library.warming ? "Loading model…" : library.readiness(speech),
                    ready: ready && !library.warming)
                Spacer(minLength: 4)
                if !ready {
                    installation.disabled(locked)
                } else {
                    Button("Storage…") { navigation.inspect(.storage) }
                }
            }
            .frame(minHeight: 26)
        }
    }

    @ViewBuilder private var installation: some View {
        if let model = speech.model {
            if library.pendingDrive != nil {
                Button("Check Drive…") { coordinator.refresh(checkDrive: true) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("setup.checkDrive")
            } else if let offer = library.offer(for: model) {
                Button(offer.label) { library.install(model, preferences: settings) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("setup.download")
                if offer.saved != nil { Button("Storage…") { navigation.inspect(.storage) } }
            } else if !library.checking {
                Button("Check Again") { coordinator.refresh() }
                Button("Storage…") { navigation.inspect(.storage) }
            }
        } else if library.apple[speech] == .download {
            Button("Install with macOS…") { library.installApple(speech, preferences: settings) }
                .buttonStyle(.borderedProminent)
        } else if library.apple[speech] == .unsupported {
            Text("Choose a different model.").foregroundStyle(GuideColor.detail)
        } else {
            Button("Check Again") { coordinator.refresh() }
        }
    }
}
