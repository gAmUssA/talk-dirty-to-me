import AppKit
import Testing

@testable import DictationKit

@Test func restorationFailureNeverTurnsAProtectedTransitionIntoCopy() {
    let blocked = DeliveryReceipt.Outcome.blocked
    let changed = DeliveryReceipt.Outcome.copy(.editor(.changed))
    func refused() throws(ClipboardFailure) { throw .restore }
    #expect(blocked.restoringClipboard(using: {}) == .blocked)
    #expect(changed.restoringClipboard(using: {}) == changed)
    let failure = blocked.restoringClipboard(using: refused)
    #expect(failure == .blockedAndRestoreFailed)
    #expect(DeliveryReceipt(failure).result == .blocked)
    #expect(changed.restoringClipboard(using: refused) == .copy(.clipboard(.restore)))
}

@MainActor @Test func secureTransitionAfterClipboardPreparationPreventsKeystrokesAndCopy() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    try #require(session.board.setString("before", forType: .string))
    let target = session.service.capture()
    session.onRead = { $0 == 3 ? .secure : nil }
    let receipt = await session.service.deliverWithReceipt("Sample", to: target, allowPaste: true) { _ in
        Issue.record("A protected transition cannot post a paste")
    }
    #expect(receipt == DeliveryReceipt(.blocked))
    #expect(session.reads == 3)
    #expect(session.events == 0)
    #expect(!session.service.pasteInFlight)
    #expect(session.board.string(forType: .string) == "before")
}

@Test @MainActor func deliveryReceiptRequiresOneObservedDirectWrite() async throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let view = NSTextView(frame: fixture.bounds)
    fixture.focus(view)
    let service = fixture.service
    let target = service.capture()
    #expect(target.field == .textArea)
    let before = fixture.board.changeCount
    let receipt = await service.deliverWithReceipt("Swift 🎙", to: target, allowPaste: true) { _ in
        Issue.record("Direct insertion should never post a paste")
    }
    #expect(receipt == DeliveryReceipt(.inserted, attemptedDirect: true))
    #expect(receipt.result == .inserted)
    #expect(view.string == "Swift 🎙")
    #expect(fixture.board.changeCount == before)
}

@Test @MainActor func deliveryReceiptDistinguishesSkippedWritesFromFailedAttempts() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let service = session.service
    let target = service.capture()
    let before = session.board.changeCount
    #expect(target.field == .terminal)
    func check(
        _ destination: TextInsertionService.Destination, _ text: String, _ paste: Bool,
        _ expected: DeliveryReceipt.Outcome
    ) async {
        let receipt = await service.deliverWithReceipt(text, to: destination, allowPaste: paste) { _ in
            Issue.record("Unexpected review")
        }
        #expect(receipt == DeliveryReceipt(expected))
    }
    await check(.manual, "Sample", true, .copy(.noEditor))
    await check(.unavailable(.readOnly), "Sample", true, .copy(.editor(.readOnly)))
    await check(.unavailable(.accessibility), "Sample", true, .copy(.accessChanged))
    await check(target, "Sample", false, .copy(.pasteDisabled))
    await check(target, "Line\nbreak", true, .copy(.singleLine))
    await check(.secure, "Sample", true, .blocked)
    await check(.unverifiedSecureInput, "Sample", true, .blocked)
    session.onRead = { _ in .unavailable(.accessibility) }
    let denied = await service.deliverWithReceipt("Sample", to: target, allowPaste: true) { _ in
        Issue.record("No typing access")
    }
    #expect(denied == DeliveryReceipt(.copy(.editor(.accessibility))))
    #expect(denied.result == .accessRequired)
    session.onRead = { _ in session.focus(container: session.pane) }
    defer { session.onRead = nil }
    let moved = await service.deliverWithReceipt("Sample", to: target, allowPaste: true) { _ in
        Issue.record("Wrong window")
    }
    #expect(moved == DeliveryReceipt(.copy(.editor(.changed))))
    #expect(session.board.changeCount == before)
    #expect(session.events == 0)
}

@Test @MainActor func deliveryReceiptIdentifiesARefusedClipboardWithoutReadingItsContents() async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    let type = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    try #require(session.board.setString("PRIVATE", forType: type))
    let before = session.board.changeCount
    let receipt = await session.service.deliverWithReceipt(
        "Sample", to: session.service.capture(), allowPaste: true
    ) { _ in Issue.record("Unexpected paste") }
    #expect(receipt == DeliveryReceipt(.copy(.clipboard(.unavailable))))
    #expect(session.board.changeCount == before)
    #expect(session.events == 0)
}

@Test(.timeLimit(.minutes(1)), arguments: [PasteReview.Verification.confirmed, .checkPaste, .unconfirmed, .blocked])
@MainActor func deliveryReceiptWaitsForPasteEvidence(_ verification: PasteReview.Verification) async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    try #require(session.board.setString("original", forType: .string))
    let before = session.focus(location: 0)
    let after: PasteSession.Focus =
        switch verification {
        case .confirmed: session.focus(location: 5)
        case .checkPaste: before
        case .unconfirmed: .unavailable(.changed)
        case .blocked: .secure
        }
    session.onRead = { $0 == 4 ? after : before }
    let (stream, response) = AsyncStream.makeStream(of: PasteReview.self)
    let service = session.service
    let receipt = await service.deliverWithReceipt("Swift", to: service.capture(), allowPaste: true) { review in
        #expect(!service.pasteInFlight)
        #expect(session.board.string(forType: .string) == "original")
        response.yield(review)
        response.finish()
    }
    try #require(receipt == DeliveryReceipt(.pastePosted))
    #expect(service.pasteInFlight)
    var iterator = stream.makeAsyncIterator()
    #expect(await iterator.next() == PasteReview(verification: verification, restorationFailed: false))
    #expect(session.events == 2)
    #expect(session.reads == 4)
}

@Test @MainActor func deliveryReceiptPreservesRestorationProblemsAlongsideEvidence() {
    var warnings = [PasteIssue]()
    var count = 0
    for outcome in [PasteReview.Verification.confirmed, .checkPaste, .unconfirmed, .blocked] {
        let review = PasteReview(verification: outcome, restorationFailed: true)
        review.forward(confirmed: { count += 1 }, report: { warnings.append($0) })
    }
    let failure = PasteIssue.clipboard(ClipboardFailure.restore.localizedDescription)
    #expect(warnings == [failure, failure, .checkPaste, failure, .unconfirmed, failure])
    #expect(count == 1)
}

@Test(.timeLimit(.minutes(1)), arguments: [false, true])
@MainActor func deliveryReceiptKeepsTheUnsupportedDirectAttemptWhenPasteIsAllowed(_ paste: Bool) async throws {
    let session = PasteSession()
    defer { session.board.releaseGlobally() }
    session.host = .editor
    try #require(session.board.setString("original", forType: .string))
    // The test process's own AXApplication cannot replace selected text, even with a stale writable flag.
    let before = session.focus(location: 0, canReplaceSelection: true)
    let after = session.focus(location: 5, canReplaceSelection: true)
    session.onRead = { $0 == 4 ? after : before }
    let (stream, response) = AsyncStream.makeStream(of: PasteReview.self)
    let receipt = await session.service.deliverWithReceipt(
        "Swift", to: session.service.capture(), allowPaste: paste
    ) {
        response.yield($0)
        response.finish()
    }
    try #require(receipt.attemptedDirect)
    if paste {
        try #require(receipt.outcome == .pastePosted)
        var iterator = stream.makeAsyncIterator()
        #expect(await iterator.next()?.verification == .confirmed)
    } else {
        #expect(receipt.outcome == .copy(.pasteDisabled))
    }
    #expect(session.events == (paste ? 2 : 0))
    #expect(session.board.string(forType: .string) == "original")
}
