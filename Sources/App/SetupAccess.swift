import AVFoundation
import DictationKit
import SwiftUI

extension AVAuthorizationStatus {
    var microphoneHint: String {
        switch self {
        case .authorized: "Recording starts only when you use the shortcut or a record button."
        case .notDetermined: "Allow recording to try your voice. Audio stays on this Mac."
        case .denied: "Enable Talk Dirty to Me under Privacy & Security → Microphone."
        case .restricted: "Microphone access is restricted on this Mac. Check with its administrator."
        @unknown default: "Check microphone access in Privacy & Security."
        }
    }
}

struct SetupAccess: View {
    let preferences: PreferencesController
    @State private var requestedInsertion = false

    private var insertionHint: String {
        preferences.allowsInsertion
            ? "Put your cursor in another app. Choose Check Editor from the waveform menu to test it."
            : "Typing access is optional. You can always choose Copy and paste the text yourself."
    }

    var body: some View {
        VStack(spacing: 19) {
            GuideTitle(
                title: "You control access",
                subtitle: "Use the microphone to dictate. Let the app type for you, or copy the text yourself.")
            VStack(alignment: .leading, spacing: 12) {
                permission(
                    "Microphone", symbol: "mic.fill", detail: preferences.microphonePermission.microphoneHint
                ) {
                    if preferences.allowsRecording {
                        StatusLabel(title: "Allowed", ready: true)
                    } else if preferences.microphonePermission != .restricted {
                        let ask = preferences.microphonePermission == .notDetermined
                        Button(ask ? "Allow Microphone…" : "Open Settings…") { preferences.requestMicrophone() }
                            .buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("setup.microphone")
                    }
                }
                if preferences.allowsRecording {
                    InputPicker(preferences: preferences)
                    if preferences.inputs.isEmpty {
                        Text("No input found. Connect a microphone and check again.")
                            .foregroundStyle(GuideColor.detail)
                    }
                }
            }
            .guideInset()
            VStack(alignment: .leading, spacing: 11) {
                permission(
                    "Type into other apps", symbol: "text.cursor", detail: insertionHint
                ) {
                    if preferences.allowsInsertion {
                        StatusLabel(title: "Allowed", ready: true)
                    } else if !requestedInsertion {
                        Button("Set Up Typing…") {
                            requestedInsertion = true
                            preferences.requestInsertion()
                        }
                        .accessibilityIdentifier("setup.insertion")
                    }
                }
                if preferences.allowsInsertion {
                    Toggle(
                        "Allow temporary paste in editors and terminals", isOn: preferences.binding(\.autoPaste))
                    Text("Temporary paste uses your clipboard. Clipboard managers may save the text.")
                        .font(.callout).foregroundStyle(GuideColor.detail)
                } else if requestedInsertion {
                    TypingAccessHelp(preferences: preferences)
                }
            }
            .guideInset()
            HStack {
                Label("Audio stays in memory. Text history is optional.", systemImage: "lock")
                    .foregroundStyle(GuideColor.detail)
                Spacer()
                Button("Refresh Devices") { preferences.refresh() }
            }
            .font(.callout)
        }
    }

    private func permission<Action: View>(
        _ title: String, symbol: String, detail: String, @ViewBuilder action: () -> Action
    ) -> some View {
        HStack(spacing: 15) {
            Image(systemName: symbol)
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(GuideColor.coral)
                .frame(width: 32)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(GuideColor.detail).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            action().fixedSize()
        }
    }
}
