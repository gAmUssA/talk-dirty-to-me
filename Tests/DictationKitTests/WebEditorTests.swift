import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Testing

@testable import DictationKit

private let webPasteBundles = ["com.apple.Safari", "com.anthropic.claudefordesktop", "com.google.Chrome"]

@Test(arguments: webPasteBundles)
func webEditorsUsePasteWithoutChangingNativeFieldsOrOtherHosts(_ bundleID: String) throws {
    var tree = AccessibilityTree()
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("group", kAXGroupRole, parent: "web")
    for role in [kAXTextAreaRole, kAXTextFieldRole] {
        for (editable, value) in [(nil as Bool?, true), (true, false)] {
            tree.selections["field"] = EditorSelection(
                range: CFRange(location: 7, length: 12), enabled: true, editable: editable,
                writesSelection: true, writesValue: value)
            tree.add("field", role, parent: "group")
            for bundle in [
                "com.google.Chrome.beta", "com.apple.Notes", "com.apple.Safari.fake", "com.microsoft.VSCode",
                "com.anthropic.claudefordesktop.helper", "com.anthropic.ClaudeForDesktop"
            ] {
                tree.host = EditorProcess(pid: 77, bundleID: bundle).host
                #expect(tree.editor()?.canReplaceSelection == true)
            }
            tree.host = EditorProcess(pid: 77, bundleID: bundleID).host
            let page = try #require(tree.editor())
            #expect(!page.canReplaceSelection)
            #expect(page.readiness(allowPaste: true).contains("uses temporary paste"))
            #expect(page.readiness(allowPaste: false).contains("choose Copy"))
            tree.add("field", role, parent: "window")
            let native = try #require(tree.editor())
            #expect(native.canReplaceSelection)
            #expect(!page.sameControl(as: native))
            #expect(!native.sameControl(as: page))
        }
    }
}

@Test(arguments: webPasteBundles)
func webPasteRequiresAnEditablePageControlAndAnIdentifiedWindow(_ bundleID: String) {
    var tree = AccessibilityTree()
    tree.host = EditorProcess(pid: 77, bundleID: bundleID).host
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("field", kAXTextFieldRole, parent: "web")
    #expect(tree.failure() == .inaccessible)
    let writable = EditorSelection(
        range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: true)
    tree.selections["field"] = writable
    #expect(tree.editor()?.canReplaceSelection == false)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: false)
    #expect(tree.failure() == .readOnly)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: false, editable: true, writesSelection: true, writesValue: true)
    #expect(tree.failure() == .readOnly)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: false, writesSelection: true, writesValue: true)
    #expect(tree.failure() == .readOnly)
    tree.selections["field"] = EditorSelection(
        range: nil, enabled: true, editable: true, writesSelection: true, writesValue: true, rangeOmitted: true)
    #expect(tree.failure() == .selection)
    tree.selections["field"] = writable
    tree.add("web", "AXWebArea", parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("web", "AXWebArea", parent: "window", protected: true)
    guard case .secure = tree.resolve() else {
        Issue.record("Protected page content must block paste")
        return
    }
}

private func webFocus(
    _ bundleID: String, protected: Bool = false, webField: Bool = true, range: CFRange = CFRange()
) -> FocusResult<AXUIElement> {
    let app = AXUIElementCreateApplication(getpid())
    let web = AXUIElementCreateSystemWide()
    let window = AXUIElementCreateApplication(pid_t.max)
    let reader = EditorFocus<AXUIElement>(
        belongsToApp: { _ in true },
        link: { _, key in key == kAXFocusedWindowAttribute ? window : app },
        read: { node in
            if node == web {
                return ControlSnapshot(role: "AXWebArea", subrole: nil, protected: protected, parent: window)
            }
            if node == window {
                return ControlSnapshot(role: kAXWindowRole, subrole: nil, protected: false, parent: nil)
            }
            return ControlSnapshot(
                role: kAXTextAreaRole, subrole: nil, protected: false, parent: webField ? web : window)
        },
        selection: { _, webText in
            #expect(webText == webField)
            return EditorSelection(
                range: range, enabled: true, editable: nil, writesSelection: true, writesValue: true)
        },
        host: EditorProcess(pid: getpid(), bundleID: bundleID).host)
    return reader.resolve(pid: getpid(), application: window, system: web)
}

@Test func rexKeepsTheSamePaneWhenOnlyItsWebWrapperChanges() {
    let bundle = "com.superlogical.rex"
    guard case .found(let before) = webFocus(bundle),
        case .found(let after) = webFocus(bundle, webField: false)
    else {
        Issue.record("Expected a verified Rex pane")
        return
    }
    #expect(before.state.terminalPane && after.state.terminalPane)
    #expect(before.method(allowPaste: true) == .paste)
    #expect(after.method(allowPaste: true) == .paste)
    #expect(before.sameControl(as: after))
}

@Test(arguments: webPasteBundles)
@MainActor func webDeliveryHonorsThePasteSettingAndChecksForSecureFocusAgain(_ bundleID: String) throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("keep", forType: .string))
    let initial = board.changeCount
    var protected = false
    var events: [CGEventType] = []
    let service = TextInsertionService(
        board: board,
        post: { event, pid in
            #expect(pid == getpid())
            #expect(event.flags == .maskCommand)
            #expect(event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_V))
            events.append(event.type)
        },
        foreground: {
            .checkingSecureInput({ true }, inspect: { _ in webFocus(bundleID, protected: protected) })
        })
    let destination = service.capture()
    guard case .paste = destination.plan(allowPaste: true) else {
        Issue.record("Web editor advertised the wrong delivery method")
        return
    }
    #expect(destination.plan(allowPaste: false) == .copyOnly)
    func send(_ allowed: Bool) -> InsertionResult {
        service.deliver("Привет Swift", to: destination, allowPaste: allowed) { _ in
            Issue.record("A restored private clipboard must not trigger delayed feedback")
        }
    }
    #expect(send(false) == .manual("This field requires paste. Clipboard fallback is off."))
    protected = true
    #expect(send(true) == .blocked)
    #expect(events.isEmpty)
    #expect(board.changeCount == initial)
    protected = false
    #expect(send(true) == .pastePosted)
    #expect(events == [.keyDown, .keyUp])
    #expect(board.string(forType: .string) == "Привет Swift")
    try service.restore()
    #expect(board.string(forType: .string) == "keep")
}

@Test(arguments: webPasteBundles, [2, 3])
@MainActor func webDeliveryNeverFollowsAFieldOutOfItsWebArea(_ bundleID: String, changedAt: Int) throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("keep", forType: .string))
    var reads = 0
    let service = TextInsertionService(
        board: board, post: { _, _ in Issue.record("The field is no longer in the web area") },
        foreground: {
            reads += 1
            return webFocus(bundleID, webField: reads < changedAt)
        })
    let destination = service.capture()
    let result = service.deliver("Sample", to: destination, allowPaste: true) { _ in
        Issue.record("The paste should have stopped before posting")
    }
    #expect(result == .manual(EditorIssue.changed.message))
    #expect(!service.pasteInFlight)
    #expect(board.string(forType: .string) == "keep")
    try service.restore()
}

@Test(.timeLimit(.minutes(1)), arguments: webPasteBundles, [0, 4])
@MainActor func webDeliveryPastesOnceAndConfirmsTheResultAtTheOriginalCaret(
    _ bundleID: String, length: Int
) async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("keep", forType: .string))
    let text = "Привет 🎙"
    var range = CFRange(location: 2, length: length)
    var events: [CGEventType] = []
    let service = TextInsertionService(
        board: board,
        post: { event, pid in
            #expect(pid == getpid())
            #expect(board.string(forType: .string) == text)
            #expect(event.flags == .maskCommand)
            #expect(event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_V))
            events.append(event.type)
            if event.type == .keyUp { range = CFRange(location: 2 + text.utf16.count, length: 0) }
        },
        foreground: { webFocus(bundleID, range: range) })
    let check = service.inspectEditor(allowPaste: true)
    #expect(check.diagnostic == .ready(.web, .paste, rangeOmitted: false, secureInput: false))
    let destination = service.capture()
    #expect(!destination.isTerminalPane)
    #expect(destination.plan(allowPaste: true) == .paste(check.application))
    let (results, response) = AsyncStream.makeStream(of: Bool.self)
    let outcome = await service.deliverAndVerify(
        text, to: destination, allowPaste: true,
        confirmedPaste: {
            #expect(board.string(forType: .string) == "keep")
            response.yield(true)
            response.finish()
        },
        report: { issue in
            Issue.record("Unexpected paste warning: \(issue)")
            response.finish()
        })
    try #require(outcome == .pastePosted)
    var iterator = results.makeAsyncIterator()
    #expect(await iterator.next() == true)
    #expect(events == [.keyDown, .keyUp])
    #expect(!service.pasteInFlight)
}
