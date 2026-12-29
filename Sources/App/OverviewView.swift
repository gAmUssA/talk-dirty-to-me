import DictationKit
import SwiftUI

struct SetupReadiness {
    let speech: Bool
    let microphone: Bool
    let insertion: Bool
    var count: Int { (speech ? 1 : 0) + (microphone ? 1 : 0) }

    var title: String {
        guard speech && microphone else { return "Dictation setup" }
        return insertion ? "Ready to dictate" : "Ready to dictate with Copy"
    }
}

struct OverviewView: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var preferences: PreferencesController { coordinator.preferences }
    private var settings: Preferences { preferences.value }
    private var library: ModelLibrary { coordinator.library }
    private var readiness: SetupReadiness {
        SetupReadiness(
            speech: library.ready(settings.speech) && library.engines != nil && !library.warming
                && !library.modifying,
            microphone: preferences.allowsRecording && preferences.inputAvailable,
            insertion: preferences.allowsInsertion)
    }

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
                readinessChecklist
                if let report = coordinator.reports.current {
                    HStack {
                        Label(report.title, systemImage: report.symbol)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Last Dictation Report…") { coordinator.reports.present(report.id) }
                            .accessibilityIdentifier("overview.report")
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

    private var readinessChecklist: some View {
        let state = readiness
        return VStack(spacing: 0) {
            HStack {
                Text(state.title).font(.headline)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("overview.readiness")
                Spacer()
                Text("\(state.count) of 2 ready")
                    .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier("overview.count")
            }
            .padding(.bottom, 10)
            VStack(spacing: 0) {
                speechRow
                Divider()
                microphoneRow
                Divider()
                setupRow(
                    state.insertion, "Type into other apps · Optional",
                    state.insertion ? "Use Check Editor to test the cursor." : "Choose Copy and paste with ⌘V.",
                    optional: true
                ) {
                    Button(state.insertion ? "Privacy…" : "Set Up…") { navigation.page = .privacy }
                        .accessibilityIdentifier("overview.typing")
                }
            }
            .padding(.horizontal, 15)
            .background(.background, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.secondary.opacity(0.17)))
        }
    }

    private var speechRow: some View {
        let status = library.modifying ? "Model transfer in progress" : library.readiness(settings.speech)
        return setupRow(readiness.speech, settings.speech.name, library.warming ? "Loading model…" : status) {
            if library.needsAccess && settings.speech.model != nil {
                Button("Allow Folder…") { library.selectFolder(preferences: settings) }
            } else {
                Button("Manage…") { navigation.page = library.ready(settings.speech) ? .models : .storage }
                    .accessibilityIdentifier("overview.speech")
            }
        }
    }

    private var microphoneRow: some View {
        let detail =
            preferences.allowsRecording ? "Choose a connected input." : "Allow access to record your voice."
        return setupRow(readiness.microphone, "Microphone", readiness.microphone ? "Connected" : detail) {
            if preferences.allowsRecording {
                Button("Input…") { navigation.page = .dictation }
            } else {
                Button("Allow…") { preferences.requestMicrophone() }.buttonStyle(.borderedProminent)
            }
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
        _ complete: Bool, _ title: String, _ detail: String, optional: Bool = false,
        @ViewBuilder action: () -> Action
    ) -> some View {
        HStack(spacing: 13) {
            Image(systemName: complete ? "checkmark.circle.fill" : optional ? "text.cursor" : "circle")
                .font(.title2).frame(width: 22)
                .foregroundStyle(complete ? Color.green : Color.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                Text(detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(complete ? "Ready" : optional ? "Off" : "Needs setup")
            Spacer(minLength: 4)
            action().fixedSize()
        }
        .frame(minHeight: 54)
    }
}

struct WaveformIllustration: View {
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
