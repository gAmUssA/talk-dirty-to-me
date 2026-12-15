import Foundation
import Observation

@MainActor @Observable
final class LastDictation {
    private struct Entry {
        let text: String
        let expires: Duration
    }

    private static let lifetime = Duration.seconds(600)
    private let now: () -> Duration
    private var entry: Entry?
    private(set) var consent: UUID?
    @ObservationIgnored private var expiry: Task<Void, Never>?

    convenience init(enabled: Bool) {
        let origin = ContinuousClock.now
        self.init(enabled: enabled, now: { origin.duration(to: .now) })
    }

    init(enabled: Bool, now: @escaping () -> Duration) {
        self.now = now
        consent = enabled ? UUID() : nil
    }

    var available: Bool {
        guard let entry else { return false }
        return now() < entry.expires
    }

    func setEnabled(_ enabled: Bool) {
        guard (consent != nil) != enabled else { return }
        expire()
        consent = enabled ? UUID() : nil
    }

    private func expire() {
        expiry?.cancel()
        expiry = nil
        entry = nil
    }

    func clear() {
        expire()
        // Invalidate delayed paste receipts and pending copies created before this choice.
        if consent != nil { consent = UUID() }
    }

    func remember(_ text: String, consent captured: UUID?) {
        guard let captured, captured == consent, !text.isEmpty else { return }
        expiry?.cancel()
        entry = Entry(text: text, expires: now() + Self.lifetime)
        expiry = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.lifetime, clock: .continuous)
            } catch is CancellationError {
                return
            } catch {
                // An unavailable timer must not extend retention.
                guard !Task.isCancelled else { return }
            }
            if !Task.isCancelled { self?.expire() }
        }
    }

    func copy(using write: (String) throws -> Void) throws -> Bool {
        guard let entry else { return false }
        guard available else {
            expire()
            return false
        }
        try write(entry.text)
        return true
    }
}
