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
        if preferences.allowsInsertion { return "Dictation can replace the selection at your cursor." }
        if requestedInsertion {
            return "Turn on Talk Dirty to Me under Privacy & Security → Accessibility. Then return here."
        }
        return "Accessibility is optional. Without it, choose Copy after dictating and paste the text yourself."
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
                    } else if requestedInsertion {
                        Button("Open Settings…") { preferences.openPrivacy("Accessibility") }
                            .accessibilityLabel("Open Accessibility settings")
                    } else {
                        Button("Set Up Accessibility…") {
                            requestedInsertion = true
                            preferences.requestInsertion()
                        }
                        .accessibilityIdentifier("setup.insertion")
                    }
                }
                if preferences.allowsInsertion {
                    Toggle(
                        "Allow temporary paste when direct insertion fails", isOn: preferences.binding(\.autoPaste))
                    Text("Temporary paste uses your clipboard. Clipboard managers may save the text.")
                        .font(.callout).foregroundStyle(GuideColor.detail)
                }
            }
            .guideInset()
            HStack {
                Label("No saved audio or transcript history", systemImage: "lock")
                    .foregroundStyle(GuideColor.detail)
                Spacer()
                Button("Check Again") { preferences.refresh() }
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
