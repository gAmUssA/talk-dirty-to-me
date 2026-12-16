import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@Test func safariPageEditorsUsePasteWithoutChangingNativeFieldsOrOtherHosts() throws {
    var tree = AccessibilityTree()
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("group", kAXGroupRole, parent: "web")
    for role in [kAXTextAreaRole, kAXTextFieldRole] {
        for (editable, value) in [(nil as Bool?, true), (true, false)] {
            tree.selections["field"] = EditorSelection(
                range: CFRange(location: 7, length: 12), enabled: true, editable: editable,
                writesSelection: true, writesValue: value)
            tree.add("field", role, parent: "group")
            for bundle in ["com.google.Chrome", "com.apple.Notes", "com.apple.Safari.fake"] {
                tree.host = EditorProcess(pid: 77, bundleID: bundle).host
                #expect(tree.editor()?.canReplaceSelection == true)
            }
            tree.host = EditorProcess(pid: 77, bundleID: "com.apple.Safari").host
            let page = try #require(tree.editor())
            #expect(!page.canReplaceSelection)
            #expect(page.readiness(allowPaste: true).contains("uses temporary paste"))
            #expect(page.readiness(allowPaste: false).contains("choose Copy"))
            tree.add("field", role, parent: "window")
            #expect(tree.editor()?.canReplaceSelection == true)
        }
    }
}

@Test func safariRequiresAnEditablePageControlAndAnIdentifiedWindow() {
    var tree = AccessibilityTree()
    tree.host = EditorProcess(pid: 77, bundleID: "com.apple.Safari").host
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("field", kAXTextFieldRole, parent: "web")
    #expect(tree.failure() == .inaccessible)
    for value in [false, true] {
        tree.selections["field"] = EditorSelection(
            range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: value)
        if value {
            #expect(tree.editor()?.canReplaceSelection == false)
        } else {
            #expect(tree.failure() == .readOnly)
        }
    }
    tree.add("web", "AXWebArea", parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("web", "AXWebArea", parent: "window", protected: true)
    guard case .secure = tree.resolve() else {
        Issue.record("Protected page content must block paste")
        return
    }
}

private func safariFocus(protected: Bool) -> FocusResult<AXUIElement> {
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
            return ControlSnapshot(role: kAXTextAreaRole, subrole: nil, protected: false, parent: web)
        },
        selection: { _, webText in
            #expect(webText)
            return EditorSelection(
                range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: true)
        },
        host: EditorProcess(pid: getpid(), bundleID: "com.apple.Safari").host)
    return reader.resolve(pid: getpid(), application: window, system: web)
}

@Test @MainActor func safariDeliveryHonorsThePasteSettingAndChecksForSecureFocusAgain() throws {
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
            events.append(event.type)
        },
        foreground: {
            .checkingSecureInput({ true }, inspect: { _ in safariFocus(protected: protected) })
        })
    let destination = service.capture()
    guard case .paste = destination.plan(allowPaste: true) else {
        Issue.record("Safari page advertised the wrong delivery method")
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
