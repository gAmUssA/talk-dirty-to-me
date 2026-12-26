import DictationKit
import Foundation
import Observation

@MainActor
final class HistoryReceipt {
    private weak var history: DictationHistory?
    fileprivate let request: UUID
    fileprivate let consent: UUID
    fileprivate let started: Date
    fileprivate var redeemed = false

    fileprivate init(history: DictationHistory, request: UUID, consent: UUID, started: Date) {
        self.history = history
        self.request = request
        self.consent = consent
        self.started = started
    }

    func confirm(_ text: String) { history?.remember(text, receipt: self) }
}

@Observable @MainActor
final class DictationHistory {
    private(set) var archive: HistoryArchive?
    private(set) var failure: HistoryFailure?
    private(set) var updating = false
    var notice: String?

    private let store: HistoryStore
    private let now: () -> Date
    var referenceDate: Date { now() }
    @ObservationIgnored private var consent: UUID?
    @ObservationIgnored private var operation: UUID?
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored private var closing = false

    init(store: HistoryStore = HistoryStore(), now: @escaping () -> Date = Date.init) {
        self.store = store
        self.now = now
    }

    func load() { enqueue(.load, revoke: true) }
    func retry() {
        if failure == .keyRemoval { disable() } else { load() }
    }
    func enable(_ period: HistoryRetention) { enqueue(.enable(period), revoke: true) }
    func pause(_ value: Bool) { enqueue(.edit(.pause(value)), revoke: true) }
    func retain(_ period: HistoryRetention) { enqueue(.edit(.retain(period)), revoke: true) }
    func delete(_ id: UUID) { enqueue(.edit(.delete(id))) }
    func clear() { enqueue(.edit(.clear), revoke: true) }
    func disable() { enqueue(.disable, revoke: true) }

    func matching(_ query: String) -> [HistoryEntry] {
        archive?.matching(query, at: now()) ?? []
    }

    func receipt(for request: UUID) -> HistoryReceipt? {
        guard let consent, !closing else { return nil }
        return HistoryReceipt(history: self, request: request, consent: consent, started: now())
    }

    func remember(_ text: String, receipt: HistoryReceipt?) {
        guard let receipt, !receipt.redeemed, receipt.consent == consent, !closing else { return }
        receipt.redeemed = true
        let edit = HistoryArchive.Edit.save(id: receipt.request, createdAt: receipt.started, text: text)
        enqueue(.edit(edit))
    }

    func copy(_ id: UUID, using write: (String) throws -> Void) throws {
        guard !updating, !closing else { throw DictationError.busy }
        guard let entry = matching("").first(where: { $0.id == id }) else {
            checkExpiry()
            throw HistoryFailure.expired
        }
        try write(entry.text)
    }

    func checkExpiry() {
        guard !updating, !closing, let archive else { return }
        let instant = now()
        if archive.entries.contains(where: { !$0.current(at: instant) }) {
            enqueue(.edit(.expire))
        } else {
            scheduleExpiry()
        }
    }

    private func enqueue(_ change: HistoryStore.Change, revoke: Bool = false) {
        guard !closing else { return }
        if revoke { consent = nil }
        let id = UUID()
        operation = id
        updating = true
        notice = nil
        let previous = work
        work = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            await perform(change)
            guard operation == id else { return }
            updating = false
            work = nil
            if !closing, archive?.paused == false {
                consent = consent ?? UUID()
            }
            scheduleExpiry()
        }
    }

    private func perform(_ change: HistoryStore.Change) async {
        do {
            archive = try await store.apply(change, at: now())
            failure = nil
        } catch .tooLong {
            notice = HistoryFailure.tooLong.localizedDescription
        } catch {
            consent = nil
            archive = nil
            failure = error
        }
    }

    private func scheduleExpiry() {
        expiry?.cancel()
        guard !closing, let deadline = archive?.entries.map(\.expiresAt).min() else { return }
        let remaining = max(0, deadline.timeIntervalSince(now()))
        expiry = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(remaining), clock: .continuous)
            } catch is CancellationError {
                return
            } catch {
                self?.notice = "History couldn’t schedule deletion. Reopen History to check expiry."
                return
            }
            if !Task.isCancelled { self?.checkExpiry() }
        }
    }

    func waitForUpdates() async {
        while let work { await work.value }
    }

    func stop() {
        closing = true
        consent = nil
        expiry?.cancel()
    }

    func finish() async throws {
        stop()
        await waitForUpdates()
        archive = nil
        try await store.close()
    }
}
