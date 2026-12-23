import DictationKit
import SwiftUI

extension SpeechEngine {
    var setupHint: String {
        switch self {
        case .gigaam: "Supports 21 languages. Recommended for mixing English and Russian."
        case .gigaamDev:
            "Try “Проверь Claude Code и GitHub Actions.” Switch to Multilingual v2 for everyday Russian."
        case .gigaamDev10K:
            "Try less common package names in Russian prompts. Everyday words can turn into English names."
        case .qwen17: "Try short phrases with a pause when you switch languages."
        case .qwen06: "A smaller download for short, everyday messages."
        case .parakeet: "Fast multilingual dictation with automatic language detection."
        case .whisper: "Try this for longer sentences with both English and Russian."
        case .appleEnglish: "English only. macOS manages the speech files."
        case .appleRussian: "Russian only. Availability depends on your Mac and OS version."
        }
    }
}

extension Preferences {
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
                if speech != .gigaam {
                    GigaAMRecommendation(preferences: preferences).disabled(locked)
                    Divider()
                }
                Picker("Speech model", selection: preferences.binding(\.speech)) {
                    ForEach(SpeechEngine.allCases) { engine in
                        Text(engine == speech ? engine.name : "\(engine.name)  ·  \(library.readiness(engine))")
                            .tag(engine)
                            .disabled(library.apple[engine] == .unsupported)
                    }
                }
                .disabled(locked)
                .accessibilityIdentifier("setup.model")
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
                    Picker("Language", selection: preferences.binding(\.language)) {
                        ForEach(speech.languages) { language in
                            Text(language == .automatic ? "Both · Auto" : language.name).tag(language)
                        }
                    }
                    .pickerStyle(.segmented)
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

    private var availability: some View {
        HStack(spacing: 12) {
            if let download = library.transferring {
                Text(download.name)
                ProgressView(value: library.progress).accessibilityLabel("Download progress")
                if library.progress == 0 {
                    Text("Connecting…")
                } else if library.progress >= 0.999 {
                    Text("Finishing…")
                } else {
                    Text(library.progress, format: .percent.precision(.fractionLength(0)).rounded(rule: .down))
                        .monospacedDigit()
                }
                Button("Pause") { library.cancelDownload() }
                    .accessibilityIdentifier("setup.pauseDownload")
            } else if let transfer = library.appleTransfer {
                ProgressView().controlSize(.small)
                Text("Installing \(transfer.name)…")
                Spacer()
                Button("Cancel") { library.cancelDownload() }
            } else {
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
        }
        .frame(minHeight: 26)
    }

    @ViewBuilder private var installation: some View {
        if let model = speech.model {
            let missing = !library.checking && library.connected && library.states[model] == .missing
            if library.pendingDrive != nil {
                Button("Check Drive…") { coordinator.refresh(checkDrive: true) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("setup.checkDrive")
            } else if missing, let bytes = library.manager?.store.catalog.bytes(model) {
                let paused = library.paused(model)
                let left = bytes - (paused?.bytes ?? 0)
                let size = ByteCountFormatter.string(fromByteCount: left, countStyle: .file)
                let label = paused == nil ? "Download \(size)" : (left == 0 ? "Verify" : "Resume \(size)")
                Button(label) { library.install(model, preferences: settings) }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("setup.download")
                if paused != nil { Button("Storage…") { navigation.inspect(.storage) } }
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
