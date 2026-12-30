import AppKit
import DictationKit
import QuartzCore
import SwiftUI

@MainActor
final class RecordingPanel: NSPanel {
    private let coordinator: DictationCoordinator
    private var feedback: Feedback { coordinator.feedback }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(coordinator: DictationCoordinator, openPrivacy: @escaping () -> Void) {
        self.coordinator = coordinator
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        let host = NSHostingView(rootView: RecordingCapsule(coordinator: coordinator, openPrivacy: openPrivacy))
        host.sizingOptions = []
        contentView = host
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        isReleasedWhenClosed = false
        isRestorable = false
        setAccessibilityLabel("Dictation")
        feedback.timeWarning = { [weak self] seconds in
            self?.announce("\(seconds) seconds of recording left.")
        }
        feedback.announceInput = { [weak self] in self?.announce($0) }
    }

    func show(_ display: Feedback.Display) {
        let size: NSSize
        switch display {
        case .hidden:
            orderOut(nil)
            return
        case .copy, .message, .accessRequired:
            size = NSSize(width: 510, height: 118)
        case .editor(let review):
            size = NSSize(width: 516, height: review.expanded ? 364 : 190)
        case .recording:
            let extra = coordinator.recordingLanguage.map { $0.controlWidth + 14 } ?? 0
            size = NSSize(width: 408 + extra, height: 105)
        default:
            size = NSSize(width: 335, height: 84)
        }
        let screen =
            isVisible ? self.screen : NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let bounds = (screen ?? NSScreen.main)?.visibleFrame else { return }
        let origin = NSPoint(x: bounds.midX - size.width / 2, y: bounds.minY + 25)
        setFrame(NSRect(origin: origin, size: size).integral, display: true)
        orderFrontRegardless()
        if display == .preparing {
            // Commit the first frame before querying the foreground editor or starting the input device.
            displayIfNeeded()
            CATransaction.flush()
        }
        if var description = display.announcement {
            if display == .recording, let target = feedback.destinationLabel {
                description = "\(target). " + description
            }
            if display == .recording, let language = coordinator.recordingLanguage {
                description += " \(language.announcement)"
            }
            announce(description)
        }
    }

    private func announce(_ description: String) {
        guard NSWorkspace.shared.isVoiceOverEnabled else { return }
        NSAccessibility.post(
            element: self, notification: .announcementRequested,
            userInfo: [
                .announcement: description, .priority: NSAccessibilityPriorityLevel.high.rawValue
            ])
    }
}

extension Feedback.Display {
    var announcement: String? {
        switch self {
        case .hidden, .preparing: nil
        case .recording: "Recording. Press Escape to discard."
        case .processing: "Transcribing."
        case .message(let text): text
        case .copy(let text, _): text + " Choose Copy or Discard in the menu bar."
        case .editor(let review): review.announcement
        case .accessRequired(let copy, let notice):
            Self.accessMessage(notice: notice)
                + (copy ? " Choose Access, Copy or Discard." : " Choose Access for setup.")
        }
    }
}

struct RecordingCapsule: View {
    let coordinator: DictationCoordinator
    let openPrivacy: () -> Void
    private var feedback: Feedback { coordinator.feedback }
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let review = feedback.editorReview {
                EditorCheckView(review: review, coordinator: coordinator, openPrivacy: openPrivacy)
            } else {
                material
            }
        }
        .shadow(color: .black.opacity(0.17), radius: 8, y: 3)
        .padding(14)
    }

    @ViewBuilder private var material: some View {
        if reduceTransparency {
            opaqueContent
        } else if #available(macOS 26, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content.background(.regularMaterial, in: Capsule())
        }
    }

    var opaqueContent: some View {
        content.background(Color(nsColor: .windowBackgroundColor), in: Capsule())
    }

    private var content: some View {
        HStack(spacing: 14) {
            switch feedback.display {
            case .hidden, .editor: EmptyView()
            case .recording: recording
            case .preparing: working("Starting microphone…")
            case .processing: working("Transcribing…")
            case .message(let text): message(text, copy: false)
            case .copy(let text, _): message(text, copy: true)
            case .accessRequired(let copy, let notice):
                message(Feedback.Display.accessMessage(notice: notice), copy: copy, access: true)
                    .task { await coordinator.preferences.waitForInsertionAccess() }
            }
        }
        .font(.body)
        .padding(.vertical, 9)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity)
    }

    private var recording: some View {
        Group {
            dismissButton("Cancel dictation")
            VStack(spacing: 2) {
                if let target = feedback.target, let label = feedback.destinationLabel {
                    Label(label, systemImage: target.symbol)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(label)
                        .accessibilityIdentifier("recording.destination")
                }
                if let warning = feedback.inputWarning {
                    Label(warning, systemImage: "mic.slash.fill")
                        .font(.caption.weight(.medium))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .frame(height: 29)
                        .help(warning)
                        .accessibilityIdentifier("recording.inputWarning")
                } else if reduceMotion {
                    stationaryMeter
                } else {
                    meter
                }
            }
            .frame(maxWidth: .infinity)
            if let language = coordinator.recordingLanguage {
                RecordingLanguageControl(language: language, choose: coordinator.chooseLanguage)
            }
            recordingTime
            Button {
                coordinator.handle(.finish)
            } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(.red.gradient, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Finish dictation")
            .help("Finish dictation")
        }
    }

    private var recordingTime: some View {
        Group {
            if let seconds = feedback.remaining {
                Text("\(seconds)s left")
                    .foregroundStyle(Color(nsColor: .systemRed))
                    .accessibilityLabel(seconds == 1 ? "1 second left" : "\(seconds) seconds left")
            } else {
                Text(feedback.timer)
                    .accessibilityLabel(
                        feedback.elapsed == 1 ? "Recording 1 second" : "Recording \(feedback.elapsed) seconds")
            }
        }
        .font(.system(.body, design: .rounded, weight: .semibold))
        .monospacedDigit()
        .frame(width: 55)
    }

    private var stationaryMeter: some View {
        let peak = feedback.levels.suffix(5).max() ?? 0
        return HStack(spacing: 4) {
            Image(systemName: "mic.fill").foregroundStyle(.red)
            ForEach(0..<8, id: \.self) { index in
                let active = peak.squareRoot() > Float(index) / 8
                RoundedRectangle(cornerRadius: 2)
                    .fill(active ? Color.red : Color.secondary.opacity(0.25))
                    .frame(width: 8, height: 15)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recording")
        .accessibilityValue(peak > 0.02 ? "Sound detected" : "Quiet")
    }

    private var meter: some View {
        HStack(spacing: 2) {
            ForEach(feedback.levels.indices, id: \.self) { index in
                Capsule().frame(width: 3, height: 3 + 26 * CGFloat(feedback.levels[index]).squareRoot())
            }
        }
        .foregroundStyle(.red.gradient)
        .animation(.linear(duration: 0.055), value: feedback.levels)
        .frame(height: 30)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Listening")
    }

    private func working(_ text: String) -> some View {
        HStack(spacing: 12) {
            dismissButton("Cancel dictation")
            Spacer()
            ProgressView().controlSize(.small).accessibilityHidden(true)
            Text(text).fontWeight(.medium)
            Spacer()
        }
    }

    private func message(_ text: String, copy: Bool, access: Bool = false) -> some View {
        HStack(spacing: 10) {
            Image(systemName: copy ? "doc.on.doc" : "waveform")
                .padding(.leading, 10)
                .accessibilityHidden(true)
            Text(text).lineLimit(4).frame(maxWidth: .infinity, alignment: .leading).help(text)
            if access {
                Button("Access…", action: openPrivacy)
                    .accessibilityIdentifier("recording.access")
                    .accessibilityLabel("Review typing access for this copy")
                    .help("Open Talk Dirty to Me’s Privacy settings.")
            }
            if copy {
                Button("Copy") { coordinator.copy() }.buttonStyle(.borderedProminent)
            }
            dismissButton(copy ? "Discard text" : "Dismiss", discardText: copy)
        }
        .padding(.horizontal, 6)
    }

    private func dismissButton(_ label: String, discardText: Bool = false) -> some View {
        Button {
            if discardText { coordinator.discardText() } else { coordinator.discard() }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .frame(width: 32, height: 32)
                .background(.secondary.opacity(0.13), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}
