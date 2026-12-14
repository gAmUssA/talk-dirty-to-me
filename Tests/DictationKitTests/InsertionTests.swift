import AppKit
import Testing

@testable import DictationKit

@Test func bindingRequiresSameElementAppAndSelection() {
    func field(
        _ pid: pid_t = 77, role: String = "AXTextArea", subrole: String? = nil,
        start: Int = 7, length: Int = 1, protected: Bool = false
    ) -> FieldState {
        FieldState(
            pid: pid, role: role, subrole: subrole,
            selection: CFRange(location: start, length: length), protected: protected)
    }

    let initial = field()
    #expect(initial.allows(field(), sameElement: true))
    #expect(!initial.allows(field(), sameElement: false))
    for changed in [
        field(88), field(start: 8), field(length: 0), field(protected: true),
        field(role: "AXButton"), field(subrole: "AXSecureTextField")
    ] {
        #expect(!initial.allows(changed, sameElement: true))
    }
    let secret = field(subrole: "AXSecureTextField")
    #expect(secret.secure)
    #expect(field(role: "AXSecureTextField").secure)
    #expect(!secret.allows(secret, sameElement: true))
    #expect(!field(role: "AXWindow").editable)
}

@Test func unknownOrInvalidCaretIsNeverAnInsertionTarget() {
    func field(_ start: Int?, _ length: Int = 0) -> FieldState {
        FieldState(
            pid: 45, role: "AXTextArea", subrole: nil,
            selection: start.map { CFRange(location: $0, length: length) }, protected: false)
    }
    let caret = field(0)
    #expect(caret.allows(caret, sameElement: true))
    for invalid in [field(nil), field(-1), field(0, -1), field(NSNotFound), field(Int.max - 1, 2)] {
        #expect(!invalid.allows(invalid, sameElement: true))
        #expect(!invalid.allows(caret, sameElement: true))
        #expect(!caret.allows(invalid, sameElement: true))
        #expect(!invalid.confirmsInsertion(in: field(1), sameElement: true, utf16Count: 1))
    }
}

@Test @MainActor func privatePasteboardRestoresTypesAndHonorsNewCopy() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let item = NSPasteboardItem()
    #expect(item.setString("before", forType: .string))
    #expect(item.setData(Data([1, 2, 3]), forType: .rtf))
    #expect(board.writeObjects([item]))
    let lease = ClipboardLease(board: board)
    #expect(!lease.ownsContents)
    try lease.begin("вставить text")
    #expect(lease.ownsContents)
    #expect(board.string(forType: .string) == "вставить text")
    #expect(throws: ClipboardLease.Failure.self) { try lease.begin("other") }
    try lease.restore()
    #expect(!lease.ownsContents)
    #expect(board.string(forType: .string) == "before")
    #expect(board.data(forType: .rtf) == Data([1, 2, 3]))
    try lease.begin("temporary")
    board.clearContents()
    #expect(board.setString("another application", forType: .string))
    #expect(!lease.ownsContents)
    try lease.restore()
    #expect(board.string(forType: .string) == "another application")
    try lease.copy("manual")
    #expect(board.string(forType: .string) == "manual")
}

@Test @MainActor func concealedClipboardStaysUntouched() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    #expect(board.setData(Data(), forType: concealed))
    let before = board.changeCount
    #expect(throws: ClipboardLease.Failure.self) { try ClipboardLease(board: board).begin("text") }
    #expect(board.changeCount == before)
}

@Test @MainActor func directManualAndSecureDestinationsNeverPostEvents() {
    let delivery = TextInsertionService()
    let blocked = delivery.deliver("discard", to: .secure, allowPaste: true) { _ in Issue.record("unexpected") }
    #expect(blocked == .blocked)
    #expect(TextInsertionService.manualResult(when: .secure) == .blocked)
    #expect(
        TextInsertionService.manualResult(when: .manual)
            == .manual("No editable field was available. Copy the text manually."))
}

@Test @MainActor func emptyPasteboardReturnsToEmpty() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    board.clearContents()
    let lease = ClipboardLease(board: board)
    try lease.begin("temporary")
    #expect(board.string(forType: .string) == "temporary")
    try lease.restore()
    #expect(board.string(forType: .string) == nil)
    #expect(board.pasteboardItems?.isEmpty != false)
}

@Test @MainActor func oversizedClipboardIsPreserved() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let data = Data(repeating: 42, count: 8 * 1024 * 1024 + 1)
    let format = NSPasteboard.PasteboardType("test.data")
    #expect(board.setData(data, forType: format))
    #expect(throws: ClipboardLease.Failure.unavailable) { try ClipboardLease(board: board).begin("reject") }
    #expect(board.data(forType: format) == data)
}

@Test func pasteRequiresMatchingTargetAndAnExpectedUTF16Caret() {
    func field(_ position: Int?, length: Int = 0, pid: pid_t = 3, secure: Bool = false) -> FieldState {
        FieldState(
            pid: pid, role: "AXTextArea", subrole: nil,
            selection: position.map { CFRange(location: $0, length: length) }, protected: secure)
    }
    let original = field(5, length: 9)
    let length = "я🥝".utf16.count
    let expected = field(8)
    #expect(original.confirmsInsertion(in: expected, sameElement: true, utf16Count: length))
    #expect(!original.confirmsInsertion(in: expected, sameElement: false, utf16Count: length))
    for rejected in [field(nil), field(7), field(8, length: 1), field(8, pid: 4), field(8, secure: true)] {
        #expect(!original.confirmsInsertion(in: rejected, sameElement: true, utf16Count: length))
    }
    for start in [field(nil), field(-1), field(Int.max), field(5, secure: true)] {
        #expect(!start.confirmsInsertion(in: expected, sameElement: true, utf16Count: length))
    }
    #expect(!original.confirmsInsertion(in: original, sameElement: true, utf16Count: 0))
}

@Test(.timeLimit(.minutes(1))) @MainActor func automaticLeaseRestoresBeforeItReports() async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    #expect(board.setString("original", forType: .string))
    let lease = ClipboardLease(board: board)
    try lease.begin("temporary")
    #expect(board.string(forType: .string) == "temporary")
    let message: String? = await withCheckedContinuation { continuation in
        lease.finishAfterPaste { continuation.resume(returning: $0) }
    }
    #expect(message == nil)
    #expect(board.string(forType: .string) == "original")
    try lease.begin("next")
    try lease.restore()
    #expect(board.string(forType: .string) == "original")
}
