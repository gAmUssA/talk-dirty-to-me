import ApplicationServices
import Foundation
import Testing

@testable import DictationKit

private struct AccessibilityTree {
    typealias Control = ControlSnapshot<String>
    var controls = [
        "field": Control(role: kAXTextAreaRole, subrole: nil, protected: false, parent: "window"),
        "window": Control(role: kAXWindowRole, subrole: nil, protected: false, parent: nil)
    ]
    var links = ["app": "field"]
    var window: String? = "window"
    var selections = [
        "field": EditorSelection(
            range: CFRange(location: 3, length: 2), enabled: true, editable: nil, writesSelection: true,
            writesValue: nil)
    ]

    func resolve() -> FocusResult<String> {
        let reader = EditorFocus<String>(
            belongsToApp: { $0 != "other process" },
            link: { origin, key in
                if key == kAXFocusedWindowAttribute && origin == "app" { return window }
                return key == kAXFocusedUIElementAttribute ? links[origin] : nil
            },
            read: { controls[$0] },
            selection: { selections[$0] })
        return reader.resolve(pid: 77, application: "app", system: "system")
    }

    mutating func add(_ id: String, _ role: String, parent: String?, protected: Bool = false) {
        controls[id] = Control(role: role, subrole: nil, protected: protected, parent: parent)
    }

    func editor() -> FocusedEditor<String>? {
        guard case .found(let editor) = resolve() else { return nil }
        return editor
    }

    func failure() -> EditorIssue? {
        guard case .unavailable(let issue) = resolve() else { return nil }
        return issue
    }
}

@Test func appSystemAndWindowFocusAllRequireTheSameProcessAndWindow() throws {
    var tree = AccessibilityTree()
    let first = try #require(tree.editor())
    #expect(first.state.pid == 77)
    #expect(first.element == "field")
    #expect(first.window == "window")
    #expect(first.state.selection?.location == 3)
    #expect(first.state.selection?.length == 2)
    tree.links = ["app": "app", "system": "field"]
    #expect(tree.editor()?.element == "field")
    for source in ["system", "window"] {
        tree.links = [source: "field"]
        let linked = try #require(tree.editor())
        #expect(first.sameControl(as: linked))
        tree.links = [source: "other process"]
        #expect(tree.failure() == .changed)
    }
    tree.links = ["app": "other process", "system": "field"]
    #expect(tree.failure() == .changed)
    tree.links = [:]
    #expect(tree.failure() == .focus)
    tree.links = ["window": "field"]
    tree.add("another window", kAXWindowRole, parent: nil)
    tree.add("field", kAXTextAreaRole, parent: "another window")
    #expect(tree.failure() == .changed)
    tree.links = ["app": "field"]
    let moved = try #require(tree.editor())
    #expect(!first.sameControl(as: moved))
    tree.add("field", kAXTextAreaRole, parent: "other process")
    #expect(tree.failure() == .inaccessible)
}

@Test func focusCanPointToTheTextInsideAnEditorOrAnExplicitWindowLink() throws {
    var tree = AccessibilityTree()
    tree.add("text", kAXStaticTextRole, parent: "wrapper")
    tree.add("wrapper", kAXGroupRole, parent: "field")
    tree.links = ["app": "text"]
    let editor = try #require(tree.editor())
    #expect(editor.element == "field")
    tree.links = ["app": "window", "system": "text"]
    let viaSystem = try #require(tree.editor())
    #expect(editor.sameControl(as: viaSystem))
    tree.links = ["app": "window", "window": "text"]
    let viaWindow = try #require(tree.editor())
    #expect(editor.sameControl(as: viaWindow))
    tree.links = ["app": "window", "system": "window"]
    #expect(tree.failure() == .focus)
    tree.add("button", kAXButtonRole, parent: "field")
    tree.links = ["app": "button", "system": "field"]
    #expect(tree.failure() == .focus)
    tree.links = ["app": "wrapper", "system": "field"]
    tree.selections["wrapper"] = EditorSelection(
        range: nil, enabled: nil, editable: nil, writesSelection: nil, writesValue: nil)
    #expect(tree.editor()?.element == "field")
    tree.add("wrapper", kAXGroupRole, parent: "window")
    #expect(tree.failure() == .changed)
    tree.links = ["app": "missing"]
    #expect(tree.failure() == .inaccessible)
}

@Test func knownSecureAncestorsWinOverNestedFocusAndInsertionHints() {
    var tree = AccessibilityTree()
    tree.add("password", kAXGroupRole, parent: "window", protected: true)
    tree.add("field", kAXTextAreaRole, parent: "password")
    tree.links = ["app": "window", "system": "field"]
    guard case .secure = tree.resolve() else {
        Issue.record("A password ancestor must block the request")
        return
    }
    tree.links = ["app": "password", "system": "field"]
    guard case .secure = tree.resolve() else {
        Issue.record("A protected wrapper must block the request")
        return
    }
}

@Test func customEditorsNeedAffirmativeEditingEvidenceAndACaret() throws {
    var tree = AccessibilityTree()
    tree.add("field", kAXGroupRole, parent: "window")
    let group = try #require(tree.editor())
    #expect(group.state.editable)
    tree.add("field", "AXWebArea", parent: "window")
    #expect(tree.failure() == .focus)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: false, writesValue: false)
    let web = try #require(tree.editor())
    #expect(web.state.editable)
    #expect(web.readiness(allowPaste: true) == "Cursor found. This editor uses temporary paste.")
    #expect(
        web.readiness(allowPaste: false)
            == "This editor needs temporary paste. Enable it in Privacy or choose Copy after dictating.")
    #expect(!web.state.allows(group.state, sameElement: true))
    tree.selections["field"] = EditorSelection(
        range: nil, enabled: true, editable: true, writesSelection: true, writesValue: nil)
    #expect(tree.failure() == .selection)
    tree.add("field", kAXTextAreaRole, parent: "window")
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: false, editable: true, writesSelection: true, writesValue: nil)
    #expect(tree.failure() == .readOnly)
    tree.selections.removeAll()
    #expect(tree.failure() == .inaccessible)
}

@Test @MainActor func onlyAnElectronBundleRequestsRendererAccessibility() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let url = root.appending(path: "Contents/Frameworks/Electron Framework.framework")
    #expect(!ForegroundEditor.containsElectron(root))
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(ForegroundEditor.containsElectron(root))
    try FileManager.default.removeItem(at: url)
    try Data().write(to: url)
    #expect(!ForegroundEditor.containsElectron(root))
}

@Test @MainActor func copyExplainsMissingPermissionAndNeverRetargetsUnresolvedFocus() {
    typealias Delivery = TextInsertionService
    #expect(
        Delivery.manualResult(for: .unavailable(.focus), when: .unavailable(.accessibility))
            == .accessRequired)
    #expect(
        Delivery.manualResult(for: .unavailable(.accessibility), when: .unavailable(.accessibility))
            == .accessRequired)
    #expect(
        Delivery.manualResult(for: .unavailable(.accessibility), when: .unavailable(.focus))
            == .manual("Typing access changed. Copy this result and start again at your cursor."))
    #expect(
        Delivery.manualResult(for: .unavailable(.selection), when: .manual)
            == .manual("The editor didn’t report a single caret or selection. Choose Copy after dictating."))
    #expect(
        Delivery.manualResult(for: .unavailable(.accessibility), when: .secure) == .blocked)
}
