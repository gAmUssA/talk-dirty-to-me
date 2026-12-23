import DictationKit
import SwiftUI

@Observable @MainActor
final class InputCheck {
    private let microphone = Microphone()
    private(set) var device: InputDevice?
    private(set) var levels: [Float] = []
    private(set) var running = false
    private(set) var error: String?
    @ObservationIgnored private var meter: Task<Void, Never>?
    @ObservationIgnored private var peaks: [Float] = []

    func begin(device uid: String?) {
        clear()
        do {
            try microphone.check(device: uid)
            device = microphone.device
            levels = microphone.levels
            peaks = levels
            running = true
        } catch {
            self.error = error.localizedDescription
            return
        }
        meter = Task { [weak self] in
            let deadline = ContinuousClock.now.advanced(by: .seconds(10))
            while !Task.isCancelled, .now < deadline {
                do {
                    try await Task.sleep(for: .milliseconds(70))
                } catch is CancellationError {
                    return
                } catch {
                    self?.finish("Input check interrupted. Try again.")
                    return
                }
                guard !Task.isCancelled, self?.sample() == true else { return }
            }
            if !Task.isCancelled { self?.finish() }
        }
    }

    private func sample() -> Bool {
        switch microphone.signal {
        case .disconnected:
            finish("Microphone disconnected. Reconnect it and check again.")
            return false
        case .stalled:
            finish("The microphone stopped sending audio. Check its connection.")
            return false
        case .active, .silent:
            levels = microphone.levels
            peaks = zip(peaks, levels).map { max($0, $1) }
            return true
        }
    }

    private func finish(_ message: String? = nil) {
        meter?.cancel()
        meter = nil
        _ = microphone.stop()
        running = false
        levels = peaks
        error = message
    }

    func clear() {
        finish()
        device = nil
        levels = []
        peaks = []
    }
}

struct InputCheckView: View {
    let preferences: PreferencesController
    @Environment(\.dismiss) private var dismiss
    private var check: InputCheck { preferences.inputCheck }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(check.device?.name ?? "Check Input", systemImage: "mic.fill")
                .font(.headline)
                .lineLimit(2)
            if let error = check.error {
                Text(error)
            } else if let device = check.device {
                Text(
                    check.running
                        ? "Speak for up to 10 seconds. Choose the channel that responds to your voice."
                        : "Peak levels from this check. Choose the channel you want to dictate with."
                )
                InputChannels(preferences: preferences, deviceID: device.id, levels: check.levels)
                Text("Only levels are measured. Your choice is saved for this microphone.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            HStack {
                if !check.running {
                    Button("Check Again") { check.begin(device: preferences.value.microphone) }
                }
                Spacer()
                Button(check.running ? "Stop and Close" : "Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 350)
        .fixedSize(horizontal: false, vertical: true)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willResignActiveNotification)) { _ in
            check.clear()
            dismiss()
        }
        .onChange(of: check.device) { _, current in
            if current == nil && check.error == nil { dismiss() }
        }
        .onDisappear { check.clear() }
    }
}

struct InputChannels: View {
    let preferences: PreferencesController
    let deviceID: String
    let levels: [Float]

    var body: some View {
        let selected = preferences.value.channel(for: deviceID)
        if selected > levels.count {
            Text("Channel \(selected) is unavailable. Choose another channel.")
                .font(.callout)
        }
        ScrollView {
            VStack(spacing: 4) {
                ForEach(levels.indices, id: \.self) { index in
                    let number = index + 1
                    let level = levels[index]
                    Button {
                        preferences.chooseChannel(number, for: deviceID)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: number == selected ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(number == selected ? Color.accentColor : .secondary)
                            Text("Channel \(number)").monospacedDigit()
                            ProgressView(value: level).accessibilityHidden(true)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 34)
                        .background(.quaternary.opacity(number == selected ? 1 : 0), in: .rect(cornerRadius: 8))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("input.channel.\(number)")
                    .accessibilityLabel("Channel \(number)")
                    .accessibilityValue(Text(level, format: .percent.precision(.fractionLength(0))))
                    .accessibilityAddTraits(number == selected ? .isSelected : [])
                }
            }
        }
        .frame(height: min(190, CGFloat(levels.count) * 38))
        .scrollBounceBehavior(.basedOnSize)
    }
}
