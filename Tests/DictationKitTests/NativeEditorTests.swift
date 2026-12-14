import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@MainActor
private final class UnresponsiveTextView: NSTextView {
    override func setAccessibilitySelectedText(_ selectedText: String?) {}
}

@MainActor
private final class LocalEditor {
    private static let launch: Void = {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.finishLaunching()
    }()

    let bounds = NSRect(x: 0, y: 0, width: 400, height: 96)
    let window: NSWindow
    let board = NSPasteboard.withUniqueName()
    let service: TextInsertionService

    init() {
        _ = Self.launch
        window = NSWindow(contentRect: bounds, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        // Limit both focus sources to this test process, including on Macs with Accessibility permission.
        let pid = ProcessInfo.processInfo.processIdentifier
        let root = AXUIElementCreateApplication(pid)
        service = TextInsertionService(board: board) {
            EditorFocus.live(pid: pid).resolve(pid: pid, application: root, system: root)
        }
    }

    func focus(_ view: NSView) {
        window.contentView = view
        window.makeKeyAndOrderFront(nil)
        #expect(window.makeFirstResponder(view))
    }

    func insert(_ destination: TextInsertionService.Destination) -> InsertionResult {
        service.deliver("Проверь Swift", to: destination, allowPaste: false) { _ in
            Issue.record("Unexpected asynchronous paste")
        }
    }

    func close() {
        window.close()
        board.releaseGlobally()
    }
}

@Test @MainActor func focusedAppKitControlsReceiveTextOnlyAtTheOriginalSelection() throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let service = fixture.service
    #expect(fixture.board.setString("original", forType: .string))
    let text = NSTextView(frame: fixture.bounds)
    text.string = "Before [replace] after"
    fixture.focus(text)
    text.setSelectedRange(NSRange(location: 7, length: 9))
    #expect(
        service.editorStatus(allowPaste: false) == .ready("Cursor found. This editor supports direct insertion."))
    #expect(text.string == "Before [replace] after")
    let selected = service.capture()
    #expect(fixture.insert(selected) == .inserted)
    #expect(text.string == "Before Проверь Swift after")
    #expect(text.selectedRange() == NSRange(location: 20, length: 0))

    let initial = service.capture()
    text.setSelectedRange(NSRange(location: 0, length: 0))
    #expect(fixture.insert(initial) == .manual("The destination changed. Copy your text when ready."))
    #expect(text.string == "Before Проверь Swift after")
    let previous = service.capture()
    for field in [
        NSTextField(frame: fixture.bounds), NSSearchField(frame: fixture.bounds), NSComboBox(frame: fixture.bounds)
    ] {
        fixture.focus(field)
        #expect(fixture.insert(previous) == .manual("The destination changed. Copy your text when ready."))
        let editor = try #require(field.currentEditor())
        #expect(editor.string.isEmpty)
        #expect(fixture.insert(service.capture()) == .inserted)
        #expect(editor.string == "Проверь Swift")
    }

    #expect(fixture.board.string(forType: .string) == "original")
}

@Test @MainActor func secureReadOnlyAndUnconfirmedWritesCannotTriggerAnotherAttempt() throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let service = fixture.service
    #expect(fixture.board.setString("original", forType: .string))
    fixture.focus(NSTextField(frame: fixture.bounds))
    let previousField = service.capture()
    let password = NSSecureTextField(frame: fixture.bounds)
    fixture.focus(password)
    #expect(service.editorStatus(allowPaste: true) == .secure)
    #expect(service.editorStatus(allowPaste: true).message == "Secure input is active. Dictation is blocked.")
    #expect(fixture.insert(previousField) == .blocked)
    #expect(fixture.insert(service.capture()) == .blocked)
    #expect(password.stringValue.isEmpty)
    let readOnly = NSTextView(frame: fixture.bounds)
    readOnly.isEditable = false
    readOnly.isSelectable = true
    readOnly.string = "Keep this"
    fixture.focus(readOnly)
    let protected = service.capture()
    #expect(
        fixture.insert(protected)
            == .manual("This field doesn’t allow editing. Choose Copy after dictating."))
    #expect(readOnly.string == "Keep this")

    let unresponsive = UnresponsiveTextView(frame: fixture.bounds)
    fixture.focus(unresponsive)
    #expect(fixture.insert(protected) == .manual("This field doesn’t allow editing. Choose Copy after dictating."))
    let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    #expect(fixture.board.setData(Data(), forType: concealed))
    let result = service.deliver("Once", to: service.capture(), allowPaste: true) { _ in
        Issue.record("An ambiguous write must never trigger a paste")
    }
    #expect(result == .manual("Insertion could not be confirmed. Check the destination before copying."))
    #expect(unresponsive.string.isEmpty)
    #expect(fixture.board.string(forType: .string) == "original")
    try service.copy("Copy on request")
    #expect(fixture.board.string(forType: .string) == "Copy on request")
}

@Test @MainActor func changesToProcessTrustNeverRedirectTextOrModifyTheClipboard() throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let text = NSTextView(frame: fixture.bounds)
    text.string = "Keep this"
    fixture.focus(text)
    #expect(fixture.board.setString("original", forType: .string))
    let denied = TextInsertionService(board: fixture.board) { .unavailable(.accessibility) }
    let report = denied.editorStatus(allowPaste: true)
    #expect(report == .unavailable(.accessibility))
    #expect(report.message == "macOS hasn’t given this copy permission to type in other apps.")
    let original = fixture.service.capture()
    guard case .editable = original else {
        Issue.record("Expected an editable control before revocation")
        return
    }
    let revoked = denied.deliver("Never insert", to: original, allowPaste: true) { _ in
        Issue.record("Unexpected paste after revocation")
    }
    #expect(revoked == .accessRequired)
    #expect(
        fixture.insert(denied.capture())
            == .manual("Typing access changed. Copy this result and start again at your cursor."))
    #expect(text.string == "Keep this")
    #expect(fixture.board.string(forType: .string) == "original")
    try denied.copy("Requested copy")
    #expect(fixture.board.string(forType: .string) == "Requested copy")
}
