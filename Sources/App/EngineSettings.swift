import DictationKit
import SwiftUI

struct EngineSettings: View {
    let preferences: PreferencesController
    let library: ModelLibrary
    let navigation: SettingsNavigation
    private var settings: Preferences { preferences.value }

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(
                title: "AI Models", text: "Choose a voice model and a separate editor for Clean mode.")
            Form {
                Section("Speech recognition") {
                    if settings.recommendsGigaAM {
                        GigaAMRecommendation(preferences: preferences)
                    }
                    SpeechModelPicker(engine: settings.speech, navigation: navigation)
                        .disabled(preferences.needsReset)
                    if settings.speech == .tinyASR || settings.speech.model?.gigaAMVariant != nil {
                        Text(settings.speech.setupHint)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if settings.speech == .gigaam {
                        GigaAMLanguageHint(preferences: preferences)
                    } else if languages.count > 1 {
                        SpokenLanguagePicker(preferences: preferences, languages: languages)
                            .accessibilityIdentifier("speech.language")
                    } else {
                        LabeledContent("Language", value: settings.speechLanguageLabel)
                    }
                    LabeledContent("Status") {
                        StatusLabel(
                            title: library.readiness(settings.speech), ready: library.ready(settings.speech))
                        if !library.ready(settings.speech) {
                            Button("Manage…") { navigation.page = .storage }
                        }
                    }
                    if settings.speech.supportsPauseDetection && settings.language == .automatic {
                        Toggle(isOn: preferences.binding(\.splitAtPauses)) {
                            Text("Detect language after pauses")
                            Text("Helps when you switch between English and Russian.")
                        }
                    }
                }
                Section("Text processing") {
                    StylePicker(preferences: preferences)
                    Picker("Engine", selection: preferences.binding(\.text)) {
                        ForEach(TextEngine.allCases) { Text($0.name).tag($0) }
                    }
                    if settings.text == .apple || settings.text == .automatic {
                        Toggle("Fall back to Qwen3 1.7B", isOn: preferences.binding(\.fallbackToQwen))
                    }
                    Text(explanation)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Section {
                    LabeledContent("Apple Intelligence") {
                        StatusLabel(title: library.intelligence.rawValue, ready: library.intelligence == .ready)
                    }
                    Button("Manage Downloads and Storage…") { navigation.page = .storage }
                }
            }
            .formStyle(.grouped)
        }
    }

    private var languages: [SpeechLanguage] {
        library.engines?.supportedLanguages(for: settings.speech) ?? settings.speech.languages
    }

    private var explanation: String {
        guard settings.style == .clean else { return "Only Clean uses the text engine." }
        if settings.language == .ukrainian && settings.text != .none {
            return "For Ukrainian, Clean uses Natural formatting and your saved spellings."
        }
        switch settings.text {
        case .none: return "With no text engine selected, Clean keeps the original transcription."
        case .qwen:
            return library.installed.contains(.cleanup)
                ? "Qwen processes English and Russian on this Mac."
                : "Download Qwen in Storage. Until then, Clean keeps the original words."
        case .apple, .automatic:
            let fallback = settings.fallbackToQwen && library.installed.contains(.cleanup)
            let detail = fallback ? "Qwen handles unsupported text." : "Other text keeps its original wording."
            return "Apple Intelligence processes supported languages when ready. " + detail
        }
    }
}

struct SpokenLanguagePicker: View {
    let preferences: PreferencesController
    let languages: [SpeechLanguage]
    private var settings: Preferences { preferences.value }
    private var canUseUkrainian: Bool {
        settings.language == .ukrainian || (settings.language == .keyboard && languages.contains(.ukrainian))
            || (settings.language == .automatic && settings.speech == .tinyASR)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Picker("Language", selection: preferences.binding(\.language)) {
                ForEach(languages) { Text($0.name).tag($0) }
            }
            .pickerStyle(.menu)
            if settings.language == .keyboard {
                Text(settings.keyboardGuidance)
                    .font(.callout)
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if settings.style == .clean && settings.text != .none && canUseUkrainian {
                Text("Clean uses Natural formatting for Ukrainian.")
                    .font(.callout)
                    .foregroundStyle(GuideColor.detail)
            }
        }
    }
}
