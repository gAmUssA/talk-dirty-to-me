import AppKit
import DictationKit
import SwiftUI

enum PracticeRequirement: Equatable {
    case transfer, loading, speech, microphone, input

    static func check(
        transferring: Bool, ready: Bool, warming: Bool, allowed: Bool, inputFound: Bool
    ) -> Self? {
        if transferring { return .transfer }
        if !ready { return .speech }
        if !allowed { return .microphone }
        if !inputFound { return .input }
        return warming ? .loading : nil
    }

    var message: String {
        switch self {
        case .transfer: "Wait for the model transfer to finish."
        case .loading: "Getting your speech model ready…"
        case .speech: "Practice needs an available speech model."
        case .microphone: "Allow microphone access to try your voice."
        case .input: "Connect a microphone or choose another input."
        }
    }

    var step: SetupStep {
        switch self {
        case .transfer, .loading, .speech: .speech
        case .microphone, .input: .access
        }
    }
}

extension DictationCoordinator {
    func togglePractice() {
        guard focusedSetup?() == .practice, !busy || output.practicing else { return }
        handle(.toggle)
    }

    var practiceRequirement: PracticeRequirement? {
        let settings = preferences.value
        return PracticeRequirement.check(
            transferring: library.modifying, ready: library.ready(settings.speech) && library.engines != nil,
            warming: library.warming, allowed: preferences.allowsRecording, inputFound: preferences.inputAvailable)
    }
}

struct SetupPractice: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var settings: Preferences { coordinator.preferences.value }
    private var output: DictationOutput { coordinator.output }

    var body: some View {
        VStack(spacing: 19) {
            GuideTitle(
                title: "Try it here",
                subtitle: "Practice stays in this window. Nothing goes to another app or your clipboard.")
            VStack(spacing: 16) {
                Text("\(settings.speech.name)  ·  \(settings.style.name)")
                    .font(.callout.weight(.medium))
                    .foregroundStyle(GuideColor.detail)
                if coordinator.busy {
                    active
                } else {
                    result
                    if navigation.editingSpelling, let sample = output.sample {
                        PracticeSpelling(
                            coordinator: coordinator, navigation: navigation,
                            sample: sample.beforeVocabulary ?? sample.text)
                    } else if let missing = coordinator.practiceRequirement {
                        HStack {
                            Text(missing.message)
                            Button(missing.step == .speech ? "Check Speech" : "Check Access") {
                                navigation.move(to: missing.step)
                            }
                            .accessibilityIdentifier("setup.resolve")
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        record
                    }
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 176)
            .guideInset()
            HStack(alignment: .center, spacing: 14) {
                Image(systemName: "waveform")
                    .font(.system(size: 22, weight: .medium))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Use the Dock, ⌘Tab, or the menu bar waveform").font(.headline)
                    Text(afterSetup)
                        .foregroundStyle(GuideColor.detail)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
        }
        .onChange(of: output.sample) { _, result in
            if result == nil { navigation.editingSpelling = false }
            guard result != nil, NSWorkspace.shared.isVoiceOverEnabled else { return }
            NSAccessibility.post(
                element: NSApplication.shared, notification: .announcementRequested,
                userInfo: [
                    .announcement: "Practice transcript ready.",
                    .priority: NSAccessibilityPriorityLevel.high.rawValue
                ])
        }
    }

    private var afterSetup: String {
        if coordinator.practiceRequirement != nil {
            return "You can finish now and reopen Setup Guide from the waveform menu whenever you’re ready."
        }
        let delivery =
            coordinator.preferences.allowsInsertion
            ? "Click in an editor and use your shortcut to dictate there."
            : "In an editor, use the shortcut, then choose Copy and paste the text yourself."
        return delivery + " Change your model, style, or shortcut in Settings."
    }

    @ViewBuilder private var result: some View {
        if let transcript = output.sample {
            Text(transcript.text)
                .font(.system(size: 21, weight: .medium, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel("Your practice transcript. \(transcript.text)")
            if let notice = transcript.notice { Text(notice).foregroundStyle(GuideColor.detail) }
            if let before = transcript.beforeVocabulary {
                Text("Before vocabulary · \(before)")
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("setup.beforeVocabulary")
            }
            if output.canTeachSpelling && settings.allowsVocabulary && !navigation.editingSpelling {
                if settings.vocabulary?.enabled == false {
                    Button("Vocabulary is paused. Review spellings…") { navigation.inspect(.vocabulary) }
                } else {
                    Button("Teach a spelling…") { navigation.editingSpelling = true }
                        .accessibilityIdentifier("setup.teachSpelling")
                        .disabled(coordinator.library.modifying || coordinator.preferences.needsReset)
                }
            }
        } else if let issue = output.issue {
            Label(issue, systemImage: "exclamationmark.triangle")
                .fixedSize(horizontal: false, vertical: true)
        } else if settings.language == .keyboard {
            Label(settings.language.example, systemImage: "keyboard")
            Text("Choose a different language while recording to try it just this once.")
                .foregroundStyle(GuideColor.detail)
        } else {
            VStack(spacing: 4) {
                Text("Try saying").foregroundStyle(GuideColor.detail)
                Text("“\(settings.language.example)”")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var record: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    coordinator.togglePractice()
                } label: {
                    Label(output.sample == nil ? "Record" : "Try Again", systemImage: "mic.fill")
                }
                .buttonStyle(GuideActionStyle())
                .controlSize(.large)
                .accessibilityIdentifier("setup.record")
                if output.sample != nil || output.issue != nil {
                    Button("Clear") { coordinator.leavePractice() }
                }
            }
            Text(
                coordinator.rehearsal == .unavailable
                    ? "Use Record or choose a different shortcut in Controls."
                    : settings.shortcutHint + " Esc cancels."
            )
            .foregroundStyle(GuideColor.detail)
        }
    }

    @ViewBuilder private var active: some View {
        if !output.practicing {
            Text("Finish your current dictation before practicing.")
        } else {
            if coordinator.phase == .recording {
                PracticeMeter(feedback: coordinator.feedback)
                Text("Listening · \(coordinator.feedback.timer) / 1:00").monospacedDigit()
            } else {
                ProgressView().controlSize(.small)
                Text(coordinator.phase == .processing ? "Transcribing…" : "Starting microphone…")
            }
            HStack(spacing: 12) {
                Button("Cancel") { coordinator.leavePractice() }
                if coordinator.phase == .recording {
                    Button("Stop and Transcribe") { coordinator.togglePractice() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .controlSize(.large)
        }
    }
}

private struct PracticeSpelling: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    let sample: String
    @State private var draft = SpellingDraft()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Only the spelling and optional alias you enter are saved on this Mac.")
                .foregroundStyle(GuideColor.detail)
                .fixedSize(horizontal: false, vertical: true)
            SpellingEditor(
                preferences: coordinator.preferences, draft: $draft, sample: sample,
                cancel: { navigation.editingSpelling = false },
                saved: {
                    coordinator.updatePracticeSpelling()
                    navigation.editingSpelling = false
                })
        }
        .multilineTextAlignment(.leading)
    }
}

private struct PracticeMeter: View {
    let feedback: Feedback
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<Feedback.barCount, id: \.self) { index in
                Capsule()
                    .fill(GuideColor.coral)
                    .frame(width: 5, height: reduced ? 7 : 4 + 45 * CGFloat(feedback.levels[index]))
            }
        }
        .frame(height: 50)
        .accessibilityHidden(true)
    }
}
