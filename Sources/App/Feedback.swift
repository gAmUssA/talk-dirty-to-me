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
        case editor(EditorReview)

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
    private(set) var inputWarning: String?
    private(set) var target: RecordingTarget?
    private var profileName: String?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored var changed: ((Display) -> Void)?
    @ObservationIgnored var timeWarning: ((Int) -> Void)?
    @ObservationIgnored var announceInput: ((String) -> Void)?

    var timer: String { String(format: "%d:%02d", elapsed / 60, elapsed % 60) }

    var remaining: Int? {
        let seconds = AudioClip.maximumSeconds - elapsed
        return display == .recording && seconds <= 10 ? seconds : nil
    }

    var destinationLabel: String? {
        guard let target else { return nil }
        return [target.label, profileName].compactMap { $0 }.joined(separator: " · ")
    }

    func beginRecording(_ target: RecordingTarget, profile: String? = nil) {
        self.target = target
        profileName = profile
        present(.recording)
    }

    func update(_ microphone: Microphone, elapsed: Int) -> String? {
        let signal = microphone.signal
        let source = microphone.device?.name ?? "Microphone"
        if signal == .disconnected || signal == .stalled {
            let detail = signal == .stalled ? "stopped sending audio" : "disconnected"
            return "\(source) \(detail). Check Input in Dictation settings."
        }
        let warning = signal == .silent ? Self.silentInput(source, channel: microphone.channel ?? 1) : nil
        update(level: microphone.level, elapsed: elapsed, inputWarning: warning)
        return nil
    }

    static func silentInput(_ name: String, channel: Int) -> String {
        "No signal · Channel \(channel)\n\(name)"
    }

    func update(level: Float, elapsed: Int, inputWarning: String? = nil) {
        guard display == .recording else { return }
        if self.inputWarning != inputWarning {
            self.inputWarning = inputWarning
            if let inputWarning { announceInput?(inputWarning) }
        }
        levels.removeFirst()
        levels.append(level.isFinite ? min(1, max(0, level)) : 0)
        let warningVisible = remaining != nil
        self.elapsed = max(0, min(elapsed, AudioClip.maximumSeconds))
        if !warningVisible, let remaining, remaining > 0 { timeWarning?(remaining) }
    }

    var editorReview: EditorReview? {
        guard case .editor(let review) = display else { return nil }
        return review
    }

    func toggleReport(_ id: UUID) {
        guard var review = editorReview, review.id == id else { return }
        review.expanded.toggle()
        review.copyState = .ready
        present(.editor(review))
    }

    func copyReport(_ id: UUID, using copy: (String) throws -> Void) {
        guard var review = editorReview, review.id == id, review.expanded else { return }
        do {
            try copy(review.report)
            review.copyState = .copied
        } catch {
            review.copyState = .failed
        }
        present(.editor(review))
    }

    func dismissEditor(_ id: UUID) {
        guard editorReview?.id == id else { return }
        present(.hidden)
    }

    func accessGranted(pending: Bool = false) {
        let copy: Bool
        let notice: String?
        switch display {
        case .accessRequired(let hasText, let message): (copy, notice) = (hasText, message)
        case .editor(let review) where review.needsAccess: (copy, notice) = (pending, nil)
        default: return
        }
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
            profileName = nil
            inputWarning = nil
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
