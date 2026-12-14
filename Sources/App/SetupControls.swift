import DictationKit
import SwiftUI

struct StyleExample {
    static let spoken = "um send the update to the team"
    let preview: String
    let explanation: String

    init(_ settings: Preferences, appleReady: Bool, qwenReady: Bool) {
        switch settings.style {
        case .verbatim:
            preview = Self.spoken
            explanation = settings.style.detail
        case .natural:
            preview = TranscriptRules.natural(Self.spoken)
            explanation = settings.style.detail
        case .clean:
            let engines = TranscriptRules.candidates(for: settings)
            let available = (engines.contains(.apple) && appleReady) || (engines.contains(.qwen) && qwenReady)
            if available, let edit = CleanupEdit(Self.spoken) {
                preview = edit.proposed
                explanation = "A local editor checks each proposed cut. Here’s an approved example."
            } else {
                preview = Self.spoken
                explanation =
                    "Choose an available text model to remove fillers. Until then, Clean keeps your words."
            }
        }
    }
}

extension Preferences {
    var shortcutHint: String {
        holdToTalk
            ? "Hold \(shortcut.title) while you speak. Release to finish."
            : "Press \(shortcut.title) to start, then again to finish."
    }
}

struct SetupControls: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var preferences: PreferencesController { coordinator.preferences }
    private var settings: Preferences { preferences.value }
    private var example: StyleExample {
        StyleExample(
            settings, appleReady: coordinator.library.intelligence == .ready,
            qwenReady: coordinator.library.installed.contains(.cleanup))
    }

    var body: some View {
        VStack(spacing: 18) {
            GuideTitle(
                title: "Make it yours",
                subtitle: "Choose a shortcut and see how each style treats the same words.")
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 20) {
                    Picker("Shortcut", selection: preferences.binding(\.shortcut)) {
                        ForEach(Shortcut.allCases) { Text($0.title).tag($0) }
                    }
                    .accessibilityIdentifier("setup.shortcut")
                    Picker("Recording", selection: preferences.binding(\.holdToTalk)) {
                        Text("Press to toggle").tag(false)
                        Text("Hold to talk").tag(true)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 248)
                    .accessibilityIdentifier("setup.trigger")
                }
                ShortcutRehearsalView(coordinator: coordinator)
                Toggle("Play start and finish sounds", isOn: preferences.binding(\.sounds))
            }
            .guideInset()
            VStack(alignment: .leading, spacing: 12) {
                Picker("Style", selection: preferences.binding(\.style)) {
                    ForEach(TranscriptStyle.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("setup.style")
                HStack(spacing: 7) {
                    Image(systemName: "waveform").accessibilityHidden(true)
                    Text("“\(StyleExample.spoken)”")
                }
                .foregroundStyle(GuideColor.detail)
                Text(example.preview)
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .accessibilityLabel("Example output. \(example.preview)")
                Text(example.explanation)
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
                if settings.style == .clean {
                    HStack {
                        Picker("Text model", selection: preferences.binding(\.text)) {
                            ForEach(TextEngine.allCases) { Text($0.name).tag($0) }
                        }
                        .accessibilityIdentifier("setup.text")
                        Button("AI Models…") { navigation.inspect(.models) }
                    }
                }
            }
            .guideInset()
        }
    }
}
