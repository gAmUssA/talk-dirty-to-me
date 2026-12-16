import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Testing

@testable import DictationKit

@MainActor
private final class UnresponsiveTextView: NSTextView {
    override func setAccessibilitySelectedText(_ selectedText: String?) {}
}

@MainActor
private final class LocalEditor {
    private static let owner: NSRunningApplication = {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        application.finishLaunching()
        return .current
    }()

    let bounds = NSRect(x: 0, y: 0, width: 400, height: 96)
    let ownerName: String?
    let window: NSWindow
    let board = NSPasteboard.withUniqueName()
    let service: TextInsertionService

    init(
        host: EditorProcess.Host = .editor,
        secureInput: @escaping () -> Bool = { false },
        post: @escaping (CGEvent, pid_t) -> Void = { _, _ in Issue.record("Unexpected paste key") }
    ) {
        // Resolve the SwiftPM host before the fixture asks AppKit to look it up by PID.
        ownerName = Self.owner.localizedName
        if host == .spotlight {
            window = NSPanel(
                contentRect: bounds, styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
        } else {
            window = NSWindow(contentRect: bounds, styleMask: [.titled], backing: .buffered, defer: false)
        }
        window.isReleasedWhenClosed = false
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        // Limit both focus sources to this test process, including on Macs with Accessibility permission.
        let pid = ProcessInfo.processInfo.processIdentifier
        #expect(Self.owner.processIdentifier == pid)
        let root = AXUIElementCreateApplication(pid)
        service = TextInsertionService(board: board, post: post) {
            .checkingSecureInput(
                secureInput,
                inspect: { changed in
                    let result = EditorFocus.live(pid: pid, host: host).resolve(
                        pid: pid, application: root, system: root)
                    return changed() ? .unverifiedSecureInput(.signalChanged) : result
                })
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
    let owner = try #require(fixture.ownerName)
    let checked = service.inspectEditor(allowPaste: false)
    #expect(checked.application == owner)
    #expect(checked.diagnostic == .ready(.textArea, .insert, rangeOmitted: false, secureInput: false))
    #expect(selected.plan(allowPaste: false) == .insert(owner))
    #expect(
        service.editorStatus(allowPaste: false, includingApplication: true)
            == .ready("\(owner) · Cursor found. This editor supports direct insertion."))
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

@Test @MainActor func ordinaryAndPasswordControlsStayDistinctWhileSecureInputIsOn() throws {
    var active = true
    let fixture = LocalEditor(secureInput: { active })
    defer { fixture.close() }
    let service = fixture.service
    let text = NSTextView(frame: fixture.bounds)
    fixture.focus(text)
    #expect(fixture.board.setString("untouched", forType: .string))
    let original = fixture.board.changeCount
    #expect(service.editorStatus(allowPaste: true).message.contains("direct insertion"))
    #expect(fixture.insert(service.capture()) == .inserted)
    #expect(text.string == "Проверь Swift")
    let before = service.capture()
    active = false
    #expect(fixture.insert(before) == .blocked)
    let clear = service.capture()
    active = true
    #expect(fixture.insert(clear) == .blocked)
    #expect(text.string == "Проверь Swift")
    let target = service.capture()
    let password = NSSecureTextField(frame: fixture.bounds)
    fixture.focus(password)
    #expect(service.editorStatus(allowPaste: true) == .secure)
    let blocked = service.inspectEditor(allowPaste: true)
    #expect(blocked.application == nil)
    #expect(blocked.diagnostic == .protectedField)
    #expect(service.capture().recordingBlock == .secure)
    #expect(fixture.insert(target) == .blocked)
    #expect(password.stringValue.isEmpty)
    #expect(fixture.board.changeCount == original)
}

@Test(arguments: ["moved", "unchanged", "secure", "signal", "lost"])
@MainActor func aDelayedCaretUpdateConfirmsOneDirectWriteWithoutPasting(_ observation: String) async throws {
    let fixture = LocalEditor()
    defer { fixture.close() }
    let view = NSTextView(frame: fixture.bounds)
    fixture.focus(view)
    let app = AXUIElementCreateApplication(getpid())
    let resolver = EditorFocus.live(pid: getpid())
    let unchanged = resolver.resolve(pid: getpid(), application: app, system: app)
    let board = fixture.board
    #expect(board.setString("untouched", forType: .string))
    let version = board.changeCount
    var reads = 0
    var updated: FocusResult<AXUIElement>?
    let service = TextInsertionService(
        board: board, post: { _, _ in Issue.record("Unexpected paste") },
        foreground: {
            reads += 1
            if let updated { return updated }
            let current = resolver.resolve(pid: getpid(), application: app, system: app)
            guard reads == 3 else { return current }
            // Queue the actual post-write observation before another test window can become key.
            switch observation {
            case "moved": updated = current
            case "unchanged": updated = unchanged
            case "secure": updated = .secure
            case "signal": updated = .checkingSecureInput({ true }, inspect: { _ in current })
            default: updated = .unavailable(.focus)
            }
            return unchanged
        })
    let result = await service.deliverAndVerify("Swift 🎙", to: service.capture(), allowPaste: true) { _ in
        Issue.record("Unexpected clipboard issue")
    }
    switch observation {
    case "moved": #expect(result == .inserted)
    case "secure", "signal": #expect(result == .blocked)
    default: #expect(result == .manual("Insertion could not be confirmed. Check the destination before copying."))
    }
    #expect(view.string == "Swift 🎙")
    #expect(board.changeCount == version)
    #expect(reads == 4)
}

@Test(arguments: [false, true])
@MainActor func nativeSearchRespectsSystemOwnershipAndDoesNotWriteBehindSpotlight(secureInput: Bool) throws {
    let fixture = LocalEditor(host: .spotlight, secureInput: { secureInput })
    defer { fixture.close() }
    let search = NSSearchField(frame: fixture.bounds)
    fixture.focus(search)
    let process = NSRunningApplication.current
    let pid = process.processIdentifier
    let app = AXUIElementCreateApplication(pid)
    let owner = EditorProcess(pid: pid, bundleID: process.bundleIdentifier)
    var element: CFTypeRef?
    let result = AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &element)
    try #require(result == .success)
    let focused = try #require(element)
    let values: [AnyObject] = [focused, app]
    let found = try #require(ForegroundEditor.resolve(front: owner, values: values, ownPID: -1))
    #expect(found.owner == owner)
    #expect(found.element != nil)
    #expect(ForegroundEditor.resolve(front: owner, values: values, ownPID: pid) == nil)
    #expect(ForegroundEditor.resolve(front: owner, values: [NSNull(), app], ownPID: -1)?.owner == owner)
    #expect(ForegroundEditor.resolve(front: owner, values: [app], ownPID: -1) == nil)
    #expect(ForegroundEditor.resolve(front: owner, values: [NSNumber(value: 1), app], ownPID: -1) == nil)
    let status = fixture.service.editorStatus(allowPaste: false)
    let check = fixture.service.inspectEditor(allowPaste: false)
    #expect(check.application == "Spotlight")
    #expect(check.diagnostic == .ready(.search, .insert, rangeOmitted: false, secureInput: secureInput))
    #expect(status == .ready("Spotlight search found. Dictation can type here."))
    #expect(fixture.service.editorStatus(allowPaste: false, includingApplication: true) == status)
    #expect(fixture.insert(fixture.service.capture()) == .inserted)
    #expect(search.currentEditor()?.string == "Проверь Swift")
    let captured = fixture.service.capture()
    let behind = NSTextView(frame: fixture.bounds)
    fixture.focus(behind)
    #expect(fixture.insert(captured) == .manual("The destination changed. Copy your text when ready."))
    #expect(behind.string.isEmpty)
}

@Test(
    arguments: ["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "com.superlogical.rex"],
    [false, true])
@MainActor func nativeTerminalPanePostsOnlyCommandVToItsOwner(bundle: String, secureInput: Bool) throws {
    var events: [CGEvent] = []
    var recipients: [pid_t] = []
    let host = EditorProcess(pid: getpid(), bundleID: bundle).host
    let fixture = LocalEditor(
        host: host, secureInput: { secureInput },
        post: { event, pid in
            events.append(event)
            recipients.append(pid)
        })
    defer { fixture.close() }
    let pane = NSTextView(frame: fixture.bounds)
    pane.isEditable = false
    pane.isSelectable = true
    fixture.focus(pane)
    let service = fixture.service
    #expect(fixture.board.setString("before", forType: .string))
    #expect(service.editorStatus(allowPaste: true).message.contains("Terminal pane found"))
    let check = service.inspectEditor(allowPaste: true)
    #expect(check.diagnostic == .ready(.terminal, .paste, rangeOmitted: false, secureInput: secureInput))
    let original = service.capture()
    #expect(original.isTerminalPane)
    #expect(original.plan(allowPaste: false) == .copyOnly)
    let owner = try #require(fixture.ownerName)
    #expect(original.plan(allowPaste: true) == .paste(owner))
    #expect(service.editorStatus(allowPaste: true, includingApplication: true).message.hasPrefix(owner + " · "))
    #expect(fixture.insert(original) == .manual("This field requires paste. Clipboard fallback is off."))
    #expect(fixture.board.string(forType: .string) == "before")
    #expect(events.isEmpty)
    let sent = service.deliver("Проверь Swift", to: original, allowPaste: true) { _ in
        Issue.record("The test closes the lease before asynchronous confirmation")
    }
    #expect(sent == .pastePosted)
    let pid = ProcessInfo.processInfo.processIdentifier
    #expect(recipients == [pid, pid])
    #expect(events.map(\.type) == [.keyDown, .keyUp])
    for event in events {
        #expect(event.flags == .maskCommand)
        #expect(event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_V))
    }
    #expect(pane.string.isEmpty)
    #expect(fixture.board.string(forType: .string) == "Проверь Swift")
    try service.restore()
    #expect(fixture.board.string(forType: .string) == "before")
}

@Test @MainActor func rexRejectsASwitchedSplitPaneAndKeepsSearchAsAnEditor() throws {
    let host = EditorProcess(pid: getpid(), bundleID: "com.superlogical.rex").host
    let fixture = LocalEditor(host: host)
    defer { fixture.close() }
    let split = NSSplitView(frame: fixture.bounds)
    split.isVertical = true
    let left = NSTextView(frame: fixture.bounds)
    let right = NSTextView(frame: fixture.bounds)
    for pane in [left, right] {
        pane.isEditable = false
        pane.isSelectable = true
        pane.string = "Output"
        pane.setSelectedRange(NSRange(location: 0, length: 0))
        split.addArrangedSubview(pane)
    }
    fixture.window.contentView = split
    fixture.window.makeKeyAndOrderFront(nil)
    try #require(fixture.window.makeFirstResponder(left))
    let service = fixture.service
    #expect(fixture.board.setString("before", forType: .string))
    let before = fixture.board.changeCount
    try #require(service.editorStatus(allowPaste: true).message.contains("Terminal pane found"))
    let original = service.capture()
    try #require(fixture.window.makeFirstResponder(right))
    let result = service.deliver("Проверь Swift", to: original, allowPaste: true) { _ in
        Issue.record("Changing panes must stop the paste")
    }
    #expect(result == .manual("The destination changed. Copy your text when ready."))
    right.setSelectedRange(NSRange(location: 0, length: 2))
    #expect(service.editorStatus(allowPaste: true) == .unavailable(.selection))
    #expect(left.string == "Output")
    #expect(right.string == "Output")
    let search = NSSearchField(frame: fixture.bounds)
    fixture.focus(search)
    let field = service.capture()
    #expect(!field.isTerminalPane)
    #expect(fixture.insert(field) == .inserted)
    #expect(search.currentEditor()?.string == "Проверь Swift")
    #expect(fixture.board.changeCount == before)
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
    #expect(service.editorStatus(allowPaste: true, includingApplication: true) == .secure)
    #expect(service.editorStatus(allowPaste: true).message == "Dictation is blocked in secure fields.")
    #expect(fixture.insert(previousField) == .blocked)
    #expect(fixture.insert(service.capture()) == .blocked)
    #expect(password.stringValue.isEmpty)
    let readOnly = NSTextView(frame: fixture.bounds)
    readOnly.isEditable = false
    readOnly.isSelectable = true
    readOnly.string = "Keep this"
    fixture.focus(readOnly)
    let protected = service.capture()
    #expect(service.inspectEditor(allowPaste: true).diagnostic == .unavailable(.readOnly))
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
