import AppKit
import CryptoKit
import DictationKit
import Synchronization
import Testing

private final class TemporaryKeys: HistoryKeys {
    let removalBlocked = Mutex(false)
    let removals = Mutex(0)

    func key(create: Bool) throws(HistoryFailure) -> SymmetricKey {
        SymmetricKey(data: Data(repeating: 37, count: 32))
    }

    func remove() throws(HistoryFailure) {
        removals.withLock { $0 += 1 }
        if removalBlocked.withLock({ $0 }) { throw .key }
    }
}

@MainActor
final class HistoryFixture {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let board = NSPasteboard.withUniqueName()
    fileprivate let keys = TemporaryKeys()
    var time = Date(timeIntervalSince1970: 1_666_666_000)
    lazy var history = makeHistory()

    func makeHistory() -> DictationHistory {
        let store = HistoryStore(directory: root.appending(path: "History"), keys: keys)
        return DictationHistory(store: store, now: { [unowned self] in time })
    }

    func cleanup() {
        history.stop()
        board.releaseGlobally()
        if FileManager.default.fileExists(atPath: root.path) {
            do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
        }
    }
}

@MainActor @Test func retryFinishesKeyRemovalWithoutReopeningHistory() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let window = try GuideFixture(checkInsertion: { true }, historyFixture: fixture)
    defer { window.close() }
    let history = fixture.history
    history.enable(.hour)
    await history.waitForUpdates()
    history.remember("Delete this", receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    #expect(history.matching("").count == 1)
    fixture.keys.removalBlocked.withLock { $0 = true }
    history.disable()
    await history.waitForUpdates()
    #expect(history.failure == .keyRemoval)
    #expect(fixture.keys.removals.withLock { $0 } == 1)
    #expect(history.archive == nil)
    #expect(history.receipt(for: UUID()) == nil)
    #expect(!FileManager.default.fileExists(atPath: fixture.root.appending(path: "History/archive").path))
    var output = DictationOutput()
    let request = UUID()
    #expect(output.start(request, practice: false, history: history) { .manual })
    let display = output.feedback(for: Transcript("Copy still works"), outcome: .accessRequired)
    output.end(request, display: display)
    try output.copyPending(using: TextInsertionService(pasteboard: fixture.board).copy)
    #expect(fixture.board.string(forType: .string) == "Copy still works")
    fixture.keys.removalBlocked.withLock { $0 = false }
    window.settings.navigation.page = .history
    let view = try await showTestWindow(window)
    try capture(view, name: "History-Retry-Key")
    #expect(control("history.disable", in: view) == nil)
    try await pressTestButton("history.retry", in: view)
    await history.waitForUpdates()
    #expect(fixture.keys.removals.withLock { $0 } == 2)
    #expect(history.failure == nil)
    #expect(history.receipt(for: UUID()) == nil)
    #expect(history.archive == nil)
    try await history.finish()
}

@MainActor @Test func historyConsentCannotBeGrantedRetroactivelyOrReusedAfterRevocation() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.load()
    await history.waitForUpdates()
    #expect(history.failure == nil)
    let before = history.receipt(for: UUID())
    #expect(before == nil)
    history.enable(.day)
    await history.waitForUpdates()
    history.remember("Before consent", receipt: before)
    #expect(history.matching("").isEmpty)
    let first = try #require(history.receipt(for: UUID()))
    history.remember("Проверь Swift", receipt: first)
    history.remember("Duplicate", receipt: first)
    await history.waitForUpdates()
    let item = try #require(history.matching("swift").first)
    #expect(history.matching("").count == 1)
    let paused = try #require(history.receipt(for: UUID()))
    history.pause(true)
    #expect(history.receipt(for: UUID()) == nil)
    await history.waitForUpdates()
    #expect(history.archive?.paused == true)
    history.pause(false)
    await history.waitForUpdates()
    history.remember("From before pause", receipt: paused)
    history.delete(item.id)
    await history.waitForUpdates()
    history.remember("Already removed", receipt: first)
    #expect(history.matching("").isEmpty)
    let stale = try #require(history.receipt(for: UUID()))
    history.clear()
    await history.waitForUpdates()
    history.remember("From before clear", receipt: stale)
    #expect(history.matching("").isEmpty)
    let old = try #require(history.receipt(for: UUID()))
    history.disable()
    await history.waitForUpdates()
    #expect(history.archive == nil)
    history.enable(.hour)
    await history.waitForUpdates()
    history.remember("From previous opt-in", receipt: old)
    await history.waitForUpdates()
    #expect(history.matching("").isEmpty)
    try await history.finish()
}

@MainActor @Test func historyCopyChecksExpiryAfterSleepAndNeverExtendsTheDeadline() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.enable(.week)
    await history.waitForUpdates()
    let receipt = try #require(history.receipt(for: UUID()))
    history.remember("Phrase", receipt: receipt)
    await history.waitForUpdates()
    history.retain(.hour)
    await history.waitForUpdates()
    let entry = try #require(history.matching("").first)
    fixture.time.addTimeInterval(3_599)
    enum Rejected: Error { case write }
    #expect(throws: Rejected.write) { try history.copy(entry.id) { _ in throw Rejected.write } }
    var copied = ""
    try history.copy(entry.id) { copied = $0 }
    #expect(copied == "Phrase")
    #expect(history.matching("") == [entry])
    fixture.time.addTimeInterval(1)
    #expect(throws: HistoryFailure.expired) {
        try history.copy(entry.id) { _ in Issue.record("Expired text reached the clipboard") }
    }
    #expect(history.matching("").isEmpty)
    await history.waitForUpdates()
    #expect(history.archive?.entries.isEmpty == true)
    try await history.finish()
}

@MainActor @Test func closingHistoryDrainsAcceptedWritesAndRejectsLateCallbacks() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.enable(.week)
    await history.waitForUpdates()
    let late = try #require(history.receipt(for: UUID()))
    history.remember("First", receipt: history.receipt(for: UUID()))
    history.remember("Second", receipt: history.receipt(for: UUID()))
    history.stop()
    history.remember("Late", receipt: late)
    try await history.finish()
    #expect(history.matching("").isEmpty)
    let next = fixture.makeHistory()
    next.load()
    await next.waitForUpdates()
    #expect(next.matching("").map(\.text) == ["Second", "First"])
    try await next.finish()
}

@MainActor @Test func discardedAndUnconfirmedResultsStayOutOfHistory() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    var output = DictationOutput()
    let before = UUID()
    #expect(output.start(before, practice: false, history: history) { .manual })
    history.enable(.day)
    await history.waitForUpdates()
    _ = output.feedback(for: Transcript("Too early"), outcome: .inserted)
    output.end(before, display: .hidden)
    let practice = UUID()
    #expect(output.start(practice, practice: true, history: history) { .manual })
    #expect(output.historyReceipt == nil)
    #expect(output.receive(Transcript("Practice"), for: practice) == nil)
    output.end(practice, display: .hidden)
    #expect(!output.start(UUID(), practice: false, history: history) { .secure })
    #expect(output.historyReceipt == nil)
    #expect(!output.start(UUID(), practice: false, history: history) { .unverifiedSecureInput })
    #expect(output.historyReceipt == nil)
    #expect(output.recordingTarget(allowPaste: true) == nil)
    let cancelled = UUID()
    #expect(output.start(cancelled, practice: false, history: history) { .manual })
    output.end(cancelled, display: .hidden)
    #expect(output.receive(Transcript("Cancelled"), for: cancelled) == nil)

    for outcome in [InsertionResult.blocked, .accessRequired, .manual("Check first"), .pastePosted] {
        let id = UUID()
        #expect(output.start(id, practice: false, history: history) { .manual })
        let receipt = try #require(output.historyReceipt)
        let text = Transcript("Not confirmed")
        let display = output.feedback(for: text, outcome: outcome)
        output.end(id, display: display)
        if outcome == .pastePosted {
            _ = output.reviewPaste(text, issue: .checkPaste, terminalPane: true, receipt: receipt)
        }
        output.discardPending()
    }
    await history.waitForUpdates()
    #expect(history.matching("").isEmpty)

    try await history.finish()
}

@MainActor @Test func onlyDirectConfirmationAndVerifiedPasteSaveAutomatically() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.enable(.day)
    await history.waitForUpdates()
    var output = DictationOutput()
    let direct = UUID()
    #expect(output.start(direct, practice: false, history: history) { .manual })
    _ = output.feedback(for: Transcript("Direct"), outcome: .inserted)
    output.end(direct, display: .hidden)
    let pasted = UUID()
    #expect(output.start(pasted, practice: false, history: history) { .manual })
    let confirmation = try #require(output.historyReceipt)
    _ = output.feedback(for: Transcript("Paste"), outcome: .pastePosted)
    output.end(pasted, display: .hidden)
    await history.waitForUpdates()
    #expect(history.matching("").map(\.text) == ["Direct"])
    confirmation.confirm("Paste")
    confirmation.confirm("Duplicate")
    await history.waitForUpdates()
    #expect(history.matching("").map(\.text) == ["Paste", "Direct"])
    try await history.finish()
}

@MainActor @Test func copyingPendingTextArchivesOnceWithTheOriginalConsent() async throws {
    enum Rejected: Error { case failed }
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.enable(.hour)
    await history.waitForUpdates()
    var output = DictationOutput()
    let id = UUID()
    #expect(output.start(id, practice: false, history: history) { .manual })
    let display = output.feedback(for: Transcript("Проверь Swift"), outcome: .accessRequired)
    output.end(id, display: display)
    #expect(throws: Rejected.failed) { try output.copyPending { _ in throw Rejected.failed } }
    await history.waitForUpdates()
    #expect(history.matching("").isEmpty)
    let service = TextInsertionService(pasteboard: fixture.board)
    let interrupted = UUID()
    #expect(output.start(interrupted, practice: false, history: history) { .manual })
    output.end(interrupted, display: .hidden)
    try output.copyPending(using: service.copy)
    #expect(fixture.board.string(forType: .string) == "Проверь Swift")
    await history.waitForUpdates()
    #expect(history.matching("").map(\.id) == [id])

    let unconfirmed = UUID()
    #expect(output.start(unconfirmed, practice: false, history: history) { .manual })
    let receipt = try #require(output.historyReceipt)
    let text = Transcript("After pause")
    _ = output.feedback(for: text, outcome: .pastePosted)
    output.end(unconfirmed, display: .hidden)
    _ = output.reviewPaste(text, issue: .checkPaste, terminalPane: true, receipt: receipt)
    history.pause(true)
    await history.waitForUpdates()
    history.pause(false)
    await history.waitForUpdates()
    try output.copyPending(using: service.copy)
    await history.waitForUpdates()
    #expect(fixture.board.string(forType: .string) == "After pause")
    #expect(history.matching("").map(\.id) == [id])
    try await history.finish()
}
