import DictationKit
import SwiftUI

extension RecordingLanguage {
    var controlWidth: CGFloat {
        choices.reduce(4) { $0 + width(for: $1) }
    }

    func width(for language: SpeechLanguage) -> CGFloat {
        (language == .automatic ? 46 : 34) + (keyboard == language ? 20 : 0)
    }

    var announcement: String {
        if selected == keyboard {
            return keyboard == .automatic
                ? "No matching keyboard language. Using automatic detection."
                : "\(selected.name) from the keyboard."
        }
        return "\(selected.name) for this recording."
    }

    func help(for language: SpeechLanguage) -> String {
        if language == keyboard {
            return language == .automatic
                ? "No matching keyboard language. Detect the language for this recording."
                : "Use \(language.name) from the keyboard at the start of this recording."
        }
        return language == .automatic
            ? "Detect the language for this recording."
            : "Use \(language.name) for this recording only."
    }
}

struct RecordingLanguageControl: View {
    let language: RecordingLanguage
    let choose: (SpeechLanguage, UUID) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(language.choices) { choice in
                let selected = language.selected == choice
                Button {
                    choose(choice, language.request)
                } label: {
                    HStack(spacing: 4) {
                        if choice == language.keyboard {
                            Image(systemName: "keyboard")
                        }
                        Text(choice.code?.uppercased() ?? "Auto")
                    }
                    .font(.system(.callout, design: .rounded, weight: selected ? .bold : .medium))
                    .frame(width: language.width(for: choice), height: 30)
                    .foregroundStyle(selected ? Color(nsColor: .textBackgroundColor) : Color.primary)
                    .background {
                        if selected { Capsule().fill(Color.primary) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(language.help(for: choice))
                .accessibilityLabel(choice.name)
                .accessibilityHint(language.help(for: choice))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("recording.language.\(choice.rawValue)")
            }
        }
        .padding(2)
        .background(.secondary.opacity(0.14), in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Language for this recording")
        .accessibilityValue(language.announcement)
    }
}
