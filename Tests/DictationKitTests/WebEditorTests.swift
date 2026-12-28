import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Testing

@testable import DictationKit

private let webPasteBundles = [
    "com.apple.Safari", "com.anthropic.claudefordesktop", "com.google.Chrome", "com.brave.Browser"
]
private let embeddedEditors = ["com.anysphere.sand", "com.microsoft.VSCode", "com.openai.codex"]
private let pasteEditors = webPasteBundles + embeddedEditors

private func editorClasses(_ bundleID: String) -> [String]? {
    switch bundleID {
    case "com.anysphere.sand": ["tiptap", "ProseMirror"]
    case "com.openai.codex": ["ProseMirror", "ProseMirror-focused"]
    case "com.microsoft.VSCode": ["native-edit-context"]
    default: nil
    }
}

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
                "com.google.Chrome.beta", "com.apple.Notes", "com.apple.Safari.fake",
                "com.brave.Browser.helper", "com.brave.Browser.beta", "com.brave.Browser2",
                "com.microsoft.VSCodeInsiders", "com.microsoft.VSCode.helper",
                "com.anysphere.sand.helper", "com.anysphere.cursor",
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

@Test(arguments: pasteEditors)
func webPasteRequiresAnEditablePageControlAndAnIdentifiedWindow(_ bundleID: String) {
    var tree = AccessibilityTree()
    tree.host = EditorProcess(pid: 77, bundleID: bundleID).host
    tree.webClasses = editorClasses(bundleID)
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("field", tree.webClasses == nil ? kAXTextFieldRole : kAXTextAreaRole, parent: "web")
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
    #expect(tree.editor() == nil)
    guard case .awaitingCaret = tree.resolve() else {
        Issue.record("A verified window with no reported caret needs a fresh selection before paste")
        return
    }
    tree.selections["field"] = writable
    tree.add("web", "AXWebArea", parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("web", "AXWebArea", parent: "window", protected: true)
    guard case .secure = tree.resolve() else {
        Issue.record("Protected page content must block paste")
        return
    }
}

@Test(arguments: embeddedEditors)
func embeddedWebEditorsRequireTheExpectedHostAndControl(_ bundleID: String) throws {
    var tree = AccessibilityTree()
    tree.host = EditorProcess(pid: 77, bundleID: bundleID).host
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("field", kAXTextAreaRole, parent: "web")
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: true)
    let classes = try #require(editorClasses(bundleID))
    let other = bundleID == "com.microsoft.VSCode" ? ["ProseMirror", "tiptap"] : ["native-edit-context"]
    for invalid in [
        nil, [], other, ["ProseMirror"], ["tiptap"], ["ProseMirror-focused"], ["xterm-helper-textarea"],
        classes + ["xterm-helper-textarea"], classes.map { $0 + "-other" }
    ] {
        tree.webClasses = invalid
        #expect(tree.failure() == .inaccessible)
    }
    tree.webClasses = classes + ["focused"]
    let editor = try #require(tree.editor())
    #expect(editor.method(allowPaste: true) == .paste)
    #expect(editor.method(allowPaste: false) == .copy)
    if bundleID == "com.microsoft.VSCode" {
        tree.webClasses = ["inputarea", "monaco-mouse-cursor-text"]
        #expect(tree.editor()?.method(allowPaste: true) == .paste)
    }
    for role in [kAXTextFieldRole, kAXGroupRole] {
        tree.add("field", role, parent: "web")
        #expect(tree.failure() == .inaccessible)
    }
    tree.add("field", "AXWebArea", parent: "window")
    #expect(tree.failure() == .focus)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: true)
    #expect(tree.failure() == .inaccessible)
    tree.add("field", kAXTextAreaRole, parent: "window")
    let native = try #require(tree.editor())
    #expect(native.canReplaceSelection)
    #expect(!editor.sameControl(as: native))
    tree.add("field", kAXTextAreaRole, parent: "web")
    tree.host = EditorProcess(pid: 77, bundleID: bundleID + ".helper").host
    #expect(tree.editor()?.canReplaceSelection == true)
}

private func webFocus(
    _ bundleID: String, protected: Bool = false, webField: Bool = true, range: CFRange = CFRange(),
    terminalHelper: Bool = false
) -> FocusResult<AXUIElement> {
    let app = AXUIElementCreateApplication(getpid())
    let web = AXUIElementCreateSystemWide()
    let window = AXUIElementCreateApplication(pid_t.max)
    let reader = EditorFocus<AXUIElement>(
        belongsToApp: { _ in true },
        link: { _, key in .reported(key == kAXFocusedWindowAttribute ? window : app) },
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
        host: EditorProcess(pid: getpid(), bundleID: bundleID).host,
        webClasses: { _ in
            #expect(!protected && webField && embeddedEditors.contains(bundleID))
            return terminalHelper ? ["xterm-helper-textarea"] : editorClasses(bundleID)
        })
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

@Test(arguments: pasteEditors)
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

@Test(arguments: pasteEditors, [2, 3])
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

@Test(arguments: embeddedEditors)
@MainActor func embeddedEditorsExplainWhyAProtectedClipboardNeedsManualCopy(_ bundleID: String) throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    try #require(board.setData(Data(), forType: concealed))
    let generation = board.changeCount
    let service = TextInsertionService(
        board: board, post: { _, _ in Issue.record("Cannot replace this clipboard") },
        foreground: { webFocus(bundleID) })
    let result = service.deliver("Sample", to: service.capture(), allowPaste: true) { _ in
        Issue.record("Unexpected deferred feedback")
    }
    #expect(result == .manual("Couldn’t preserve the clipboard. Choose Copy to replace it."))
    #expect(board.changeCount == generation)
    #expect(!service.pasteInFlight)
}

@Test(arguments: embeddedEditors, [2, 3])
@MainActor func embeddedEditorCannotTurnIntoATerminalBeforePaste(_ bundleID: String, changedAt: Int) throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("keep", forType: .string))
    var reads = 0
    let service = TextInsertionService(
        board: board, post: { _, _ in Issue.record("Unexpected key event in an embedded terminal") },
        foreground: {
            reads += 1
            return webFocus(bundleID, terminalHelper: reads >= changedAt)
        })
    let destination = service.capture()
    let outcome = service.deliver("Sample", to: destination, allowPaste: true) { _ in
        Issue.record("Unexpected deferred feedback")
    }
    #expect(outcome == .manual(EditorIssue.inaccessible.message))
    #expect(!service.pasteInFlight)
    #expect(board.string(forType: .string) == "keep")
}

@Test(.timeLimit(.minutes(1)), arguments: embeddedEditors)
@MainActor func embeddedEditorWithAnUnchangedCaretDoesNotGetASecondPaste(_ bundleID: String) async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("original", forType: .string))
    var events: [CGEventType] = []
    let service = TextInsertionService(
        board: board, post: { event, _ in events.append(event.type) },
        foreground: { webFocus(bundleID) })
    let (issues, response) = AsyncStream.makeStream(of: PasteIssue.self)
    let result = await service.deliverAndVerify(
        "Sample", to: service.capture(), allowPaste: true,
        confirmedPaste: {
            Issue.record("An unchanged caret cannot confirm a paste")
            response.finish()
        },
        report: { issue in
            response.yield(issue)
            response.finish()
        })
    try #require(result == .pastePosted)
    var iterator = issues.makeAsyncIterator()
    #expect(await iterator.next() == .unconfirmed)
    #expect(events == [.keyDown, .keyUp])
    #expect(board.string(forType: .string) == "original")
}

@Test(.timeLimit(.minutes(1)), arguments: pasteEditors, [0, 4])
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
    try #require(check.diagnostic == .ready(.web, .paste, rangeOmitted: false, secureInput: false))
    #expect(
        service.inspectEditor(allowPaste: false).diagnostic
            == .ready(.web, .copy, rangeOmitted: false, secureInput: false))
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
