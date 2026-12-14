import DictationKit
import Foundation
import Observation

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
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored var changed: ((Display) -> Void)?

    var timer: String { String(format: "%d:%02d", elapsed / 60, elapsed % 60) }

    func update(level: Float, elapsed: Int) {
        guard display == .recording else { return }
        levels.removeFirst()
        levels.append(level.isFinite ? min(1, max(0, level)) : 0)
        self.elapsed = max(0, min(elapsed, AudioClip.maximumSeconds))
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
