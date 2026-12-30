import DictationKit
import SwiftUI

struct GigaAMRecommendation: View {
    let preferences: PreferencesController

    private var actionTitle: String {
        preferences.value.speech.model?.gigaAMVariant == .bilingualV4 ? "Use Multilingual v2" : "Select GigaAM"
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "globe.europe.africa.fill")
                .font(.system(size: 30))
                .foregroundStyle(GuideColor.berry.gradient)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(SpeechEngine.gigaam.name).fontWeight(.semibold)
                Text("Recommended for mixing English and Russian.")
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: 0)
            Button(actionTitle) { preferences.selectBilingualSpeech() }
                .fixedSize()
                .help("Use GigaAM Multilingual v2 without a language hint.")
                .accessibilityIdentifier("speech.selectGigaAM")
        }
    }
}

struct GigaAMLanguageHint: View {
    let preferences: PreferencesController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Language hint", selection: preferences.binding(\.language)) {
                Text("Multilingual").tag(SpeechLanguage.automatic)
                Text("Keyboard").tag(SpeechLanguage.keyboard)
                Text("English").tag(SpeechLanguage.english)
                Text("Russian").tag(SpeechLanguage.russian)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("speech.gigaamLanguage")
            Text(detail)
                .font(.callout)
                .foregroundStyle(GuideColor.detail)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var detail: String {
        switch preferences.value.language {
        case .automatic: "Try the English hint if you use English names or technical terms in Russian."
        case .keyboard: preferences.value.keyboardGuidance
        case .english: "Helps keep English terms in Russian sentences. Russian-only speech may be less accurate."
        case .russian: "Favors Russian. Choose Multilingual to switch languages without a hint."
        case .ukrainian: "Choose TinyASR or Whisper to dictate in Ukrainian."
        }
    }
}
