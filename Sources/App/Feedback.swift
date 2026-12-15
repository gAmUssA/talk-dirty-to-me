import DictationKit
import Foundation
import Observation

enum RecordingTarget: Equatable {
    case practice
    case delivery(DeliveryPlan)

    var label: String {
        switch self {
        case .practice: "Practice"
        case .delivery(.insert(let name)): name.map { "\($0) · Insert" } ?? "Insert"
        case .delivery(.paste(let name)): name.map { "\($0) · Paste" } ?? "Paste"
        case .delivery(.copyOnly): "Copy only"
        case .delivery(.blocked): "Blocked"
        }
    }

    var symbol: String {
        switch self {
        case .practice: "waveform"
        case .delivery(.insert): "text.cursor"
        case .delivery(.paste): "clipboard"
        case .delivery(.copyOnly): "doc.on.doc"
        case .delivery(.blocked): "lock"
        }
    }
}

@MainActor @Observable
final class Feedback {
    enum Display: Equatable {
        case hidden
        case preparing
        case recording
        case processing
        case message(String)
        case copy(String, brief: Bool = false)
        case accessRequired(copy: Bool, notice: String? = nil)

        var expires: Bool {
            switch self {
            case .message, .copy(_, brief: true): true
            default: false
            }
        }

        static func accessMessage(notice: String?) -> String {
            [EditorCheck.unavailable(.accessibility).message, notice].compactMap { $0 }.joined(separator: " ")
        }
    }

    static let barCount = 26
    private(set) var display: Display = .hidden
    private(set) var levels = Array(repeating: Float.zero, count: barCount)
    private(set) var elapsed = 0
    private(set) var target: RecordingTarget?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored var changed: ((Display) -> Void)?
    @ObservationIgnored var timeWarning: ((Int) -> Void)?

    var timer: String { String(format: "%d:%02d", elapsed / 60, elapsed % 60) }

    var remaining: Int? {
        let seconds = AudioClip.maximumSeconds - elapsed
        return display == .recording && seconds <= 10 ? seconds : nil
    }

    func beginRecording(_ target: RecordingTarget) {
        self.target = target
        present(.recording)
    }

    func update(level: Float, elapsed: Int) {
        guard display == .recording else { return }
        levels.removeFirst()
        levels.append(level.isFinite ? min(1, max(0, level)) : 0)
        let warningVisible = remaining != nil
        self.elapsed = max(0, min(elapsed, AudioClip.maximumSeconds))
        if !warningVisible, let remaining, remaining > 0 { timeWarning?(remaining) }
    }

    func accessGranted() {
        guard case .accessRequired(let copy, let notice) = display else { return }
        if copy {
            let detail = "Typing access is on. Copy this result. Start a new dictation at your cursor."
            present(.copy([detail, notice].compactMap { $0 }.joined(separator: " ")))
        } else {
            present(.message("Typing access is on. Return to your text field and choose Check Editor again."))
        }
    }

    func present(_ value: Display) {
        expiry?.cancel()
        expiry = nil
        if value != .recording {
            target = nil
            elapsed = 0
            levels = Array(repeating: .zero, count: Self.barCount)
        }
        display = value
        changed?(value)
        if value.expires {
            expiry = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(5))
                    self?.present(.hidden)
                } catch {
                    guard !Task.isCancelled else { return }
                    self?.present(.hidden)
                }
            }
        }
    }
}
