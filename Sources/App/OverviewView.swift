import DictationKit
import SwiftUI

struct OverviewView: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var preferences: PreferencesController { coordinator.preferences }
    private var settings: Preferences { preferences.value }
    private var library: ModelLibrary { coordinator.library }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Dictate on your Mac")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .accessibilityAddTraits(.isHeader)
                    Text("Speak English, Russian, or both in one sentence. Your voice stays on this Mac.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                shortcutCard
                VStack(spacing: 0) {
                    setupRow("cpu", settings.speech.name, library.readiness(settings.speech)) {
                        if library.needsAccess && settings.speech.model != nil {
                            Button("Allow Folder…") { library.selectFolder(preferences: settings) }
                        } else {
                            Button("Manage…") {
                                navigation.page = library.ready(settings.speech) ? .models : .storage
                            }
                        }
                    }
                    Divider()
                    setupRow("mic", "Microphone", "Required to hear your voice.") {
                        if preferences.allowsRecording {
                            StatusLabel(title: "Allowed", ready: true)
                        } else {
                            Button("Allow…") { preferences.requestMicrophone() }.buttonStyle(.borderedProminent)
                        }
                    }
                    Divider()
                    setupRow("text.cursor", "Insert into other apps", "Optional. You can always copy manually.") {
                        if preferences.allowsInsertion {
                            StatusLabel(title: "Allowed", ready: true)
                        } else {
                            Button("Set Up…") { preferences.requestInsertion() }
                        }
                    }
                }
                HStack {
                    Text("Find the waveform in your menu bar.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Setup Guide…") { navigation.openGuide() }
                    Button("Done") { navigation.closeWindow?() }
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)
                }
            }
            .padding(.horizontal, 34)
            .padding(.vertical, 29)
        }
    }

    private var shortcutCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text(settings.holdToTalk ? "Hold to talk" : "Start and finish")
                    .font(.headline)
                Spacer()
                Text(settings.shortcut.title)
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(.background, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.secondary.opacity(0.18)))
            }
            WaveformIllustration().frame(height: 45).accessibilityHidden(true)
            Text(
                settings.holdToTalk
                    ? "Click in a text field. Hold the shortcut while speaking, then release. Press Esc to discard."
                    : "Click in a text field. Press the shortcut, speak, then press it again to finish. Esc cancels."
            )
            .fixedSize(horizontal: false, vertical: true)
            .font(.callout)
        }
        .padding(19)
        .background(
            LinearGradient(
                colors: [.orange.opacity(0.12), .pink.opacity(0.10)],
                startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 18)
        )
    }

    private func setupRow<Action: View>(
        _ symbol: String, _ title: String, _ detail: String,
        @ViewBuilder action: () -> Action
    ) -> some View {
        HStack(spacing: 13) {
            Image(systemName: symbol).font(.title2).frame(width: 25).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            action()
        }
        .frame(minHeight: 63)
    }
}

private struct WaveformIllustration: View {
    var body: some View {
        Canvas { context, size in
            let count = max(1, Int(size.width / 6))
            let color = Gradient(colors: [.orange, .red, .pink])
            let gradient = GraphicsContext.Shading.linearGradient(
                color, startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)
            )
            for index in 0..<count {
                let position = Double(index) / Double(count)
                let envelope = abs(sin(position * 10.3)) * sin(position * .pi)
                let height = 3 + envelope * (0.36 + 0.64 * abs(cos(position * 64))) * (size.height - 3)
                let bar = CGRect(
                    x: position * size.width, y: (size.height - height) / 2, width: 3.4, height: height)
                context.fill(Path(roundedRect: bar, cornerRadius: 1.7), with: gradient)
            }
        }
    }
}
