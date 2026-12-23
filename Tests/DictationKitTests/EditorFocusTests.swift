import ApplicationServices
import Foundation
import Testing

@testable import DictationKit

struct AccessibilityTree {
    typealias Control = ControlSnapshot<String>
    var controls = [
        "field": Control(role: kAXTextAreaRole, subrole: nil, protected: false, parent: "window"),
        "window": Control(role: kAXWindowRole, subrole: nil, protected: false, parent: nil)
    ]
    var links = ["app": "field"]
    var failedLinks: Set<String> = []
    var failedWindow = false
    var window: String? = "window"
    var host: EditorProcess.Host = .editor
    var webClasses: [String]?
    var selections = [
        "field": EditorSelection(
            range: CFRange(location: 3, length: 2), enabled: true, editable: nil, writesSelection: true,
            writesValue: nil)
    ]

    func resolve() -> FocusResult<String> {
        let reader = EditorFocus<String>(
            belongsToApp: { $0 != "other process" },
            link: { origin, key in
                if key == kAXFocusedWindowAttribute && origin == "app" {
                    return failedWindow ? .failed : .reported(window)
                }
                if failedLinks.contains(origin) { return .failed }
                return .reported(key == kAXFocusedUIElementAttribute ? links[origin] : nil)
            },
            read: { controls[$0] },
            selection: { element, _ in selections[element] }, host: host, webClasses: { _ in webClasses })
        return reader.resolve(pid: 77, application: "app", system: "system", systemFocus: links["system"])
    }

    mutating func add(_ id: String, _ role: String, parent: String?, protected: Bool = false) {
        controls[id] = Control(role: role, subrole: nil, protected: protected, parent: parent)
    }

    func editor() -> FocusedEditor<String>? {
        guard case .found(let editor) = resolve() else { return nil }
        return editor
    }

    func failure() -> EditorIssue? {
        guard case .unavailable(let issue) = resolve().diagnostic(allowPaste: true) else { return nil }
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
    #expect(tree.failure() == .changed)
    tree.window = "another window"
    let moved = try #require(tree.editor())
    #expect(!first.sameControl(as: moved))
    tree.add("field", kAXTextAreaRole, parent: "other process")
    #expect(tree.failure() == .inaccessible)
}

@Test func nestedFocusLinksCanReachOnlyTheEditorInsideEveryWrapper() {
    for host in [EditorProcess.Host.editor, .spotlight, .terminal] {
        var tree = AccessibilityTree()
        tree.host = host
        tree.add("split", kAXSplitGroupRole, parent: "window")
        tree.add("scroll", kAXScrollAreaRole, parent: "split")
        tree.add("field", kAXTextAreaRole, parent: "scroll")
        tree.selections["field"] = EditorSelection(
            range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
        tree.links = ["app": "window", "window": "split", "split": "scroll", "scroll": "field"]
        #expect(tree.editor()?.element == "field")
        tree.links["system"] = "split"
        #expect(tree.editor()?.element == "field")
        tree.links["scroll"] = "split"
        #expect(tree.failure() == .focus)
        tree.links["scroll"] = "field"
        tree.add("field", kAXTextAreaRole, parent: "split")
        #expect(tree.failure() == .changed)
        tree.add("field", kAXTextAreaRole, parent: "scroll")
        tree.add("scroll", kAXScrollAreaRole, parent: "split", protected: true)
        if case .secure = tree.resolve() {} else { Issue.record("A protected wrapper must block delivery") }
    }
}

@Test func systemAndApplicationMustAgreeOnTheOrdinaryEditorOrItsFocusedChild() {
    var tree = AccessibilityTree()
    tree.add("second", kAXTextAreaRole, parent: "window")
    tree.selections["second"] = tree.selections["field"]
    tree.links["system"] = "second"
    #expect(tree.failure() == .changed)
    tree.add("second", kAXSecureTextFieldSubrole, parent: "window")
    if case .secure = tree.resolve() {} else { Issue.record("System focus points to a secure field") }
    tree.add("text", kAXStaticTextRole, parent: "field")
    tree.links["system"] = "text"
    #expect(tree.editor()?.element == "field")
    tree.links["system"] = "window"
    tree.links["window"] = "second"
    if case .secure = tree.resolve() {} else { Issue.record("Window focus points to a secure field") }
    tree.add("second", kAXTextFieldRole, parent: "window")
    #expect(tree.failure() == .changed)
    tree.links["window"] = "text"
    #expect(tree.editor()?.element == "field")
}

@Test func webAndIdeFocusCanPassThroughNestedGroupsWithoutScanningOtherFields() {
    var tree = AccessibilityTree()
    tree.add("web", "AXWebArea", parent: "window")
    tree.add("wrapper", kAXGroupRole, parent: "web")
    tree.add("field", kAXTextAreaRole, parent: "wrapper")
    let container = EditorSelection(
        range: nil, enabled: true, editable: nil, writesSelection: nil, writesValue: nil)
    tree.selections["web"] = container
    tree.selections["wrapper"] = container
    tree.links = ["app": "web", "web": "wrapper", "wrapper": "field"]
    #expect(tree.editor()?.element == "field")
    tree.links.removeValue(forKey: "wrapper")
    #expect(tree.failure() == .focus)
    tree.links["system"] = "field"
    #expect(tree.editor()?.element == "field")
    tree.add("field", kAXTextAreaRole, parent: "web")
    #expect(tree.failure() == .changed)
    tree.links["wrapper"] = "other process"
    #expect(tree.failure() == .changed)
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

@Test func aSystemWindowMayResolveOnlyItsOwnExplicitlyFocusedControl() throws {
    for host in [EditorProcess.Host.terminal, .spotlight] {
        var tree = AccessibilityTree()
        tree.host = host
        tree.selections["field"] = EditorSelection(
            range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
        tree.links["system"] = "window"
        let target = try #require(tree.editor())
        #expect(target.element == "field")
        #expect(target.window == "window")
        tree.window = "other window"
        #expect(tree.failure() == .changed)
        tree.add("other window", kAXWindowRole, parent: nil)
        tree.add("field", kAXTextAreaRole, parent: "other window")
        #expect(tree.failure() == .changed)
        tree.links.removeValue(forKey: "app")
        #expect(tree.failure() == .focus)
    }
}

@Test func terminalPanesUseOnlyPasteAndRequireTheSameWindowAndSelection() throws {
    var tree = AccessibilityTree()
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: false, writesSelection: false, writesValue: false)
    #expect(tree.failure() == .readOnly)
    tree.host = .terminal
    let pane = try #require(tree.editor())
    #expect(!pane.canReplaceSelection)
    #expect(pane.state.terminalPane)
    #expect(
        pane.readiness(allowPaste: true)
            == "Terminal pane found. Dictation pastes one line without pressing Return.")
    #expect(pane.readiness(allowPaste: false).contains("Enable it in Privacy"))
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: true)
    #expect(tree.editor()?.canReplaceSelection == false)
    tree.selections["field"] = EditorSelection(
        range: nil, enabled: true, editable: nil, writesSelection: nil, writesValue: nil, rangeOmitted: true)
    let omitted = try #require(tree.editor())
    #expect(omitted.state.allows(omitted.state, sameElement: true))
    #expect(!omitted.state.allows(pane.state, sameElement: true))
    #expect(!omitted.state.allows(omitted.state, sameElement: false))
    tree.selections["field"]?.rangeOmitted = false
    #expect(tree.failure() == .selection)
    tree.selections["field"] = EditorSelection(
        range: CFRange(location: 0, length: 2), enabled: true, editable: nil, writesSelection: nil, writesValue: nil
    )
    #expect(tree.failure() == .selection)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: false, editable: nil, writesSelection: nil, writesValue: nil)
    #expect(tree.failure() == .readOnly)
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: nil, writesSelection: nil, writesValue: nil)
    tree.add("field", kAXTextFieldRole, parent: "window")
    #expect(tree.failure() == .readOnly)
    tree.add("field", kAXTextAreaRole, parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("field", kAXTextAreaRole, parent: "window")
    tree.add("fragment", kAXStaticTextRole, parent: "field")
    tree.links["system"] = "fragment"
    #expect(tree.failure() == .focus)
    tree.links["system"] = "field"
    tree.add("window", kAXWindowRole, parent: nil, protected: true)
    guard case .secure = tree.resolve() else {
        Issue.record("Terminal paste must respect protected ancestors")
        return
    }
}

@Test func terminalFocusReportsMustAgreeOnThePaneInsideASplitWindow() throws {
    var tree = AccessibilityTree()
    tree.host = .terminal
    tree.add("split", kAXSplitGroupRole, parent: "window")
    tree.add("field", kAXTextAreaRole, parent: "split")
    tree.add("second", kAXTextAreaRole, parent: "split")
    tree.selections["field"] = EditorSelection(
        range: nil, enabled: true, editable: false, writesSelection: false, writesValue: false, rangeOmitted: true)
    tree.selections["second"] = tree.selections["field"]
    tree.links["system"] = "field"
    let original = try #require(tree.editor())
    #expect(original.element == "field")
    tree.links["app"] = "second"
    #expect(tree.failure() == .changed)
    tree.links["system"] = "second"
    let other = try #require(tree.editor())
    #expect(!other.sameControl(as: original))
    tree.links["app"] = "window"
    #expect(tree.editor()?.element == "second")
    tree.links.removeValue(forKey: "app")
    #expect(tree.editor()?.element == "second")
}

@Test func spotlightUsesTheSystemSearchFieldAndNeverFallsThroughToAnotherEditor() throws {
    var tree = AccessibilityTree()
    tree.host = .spotlight
    tree.controls["search"] = AccessibilityTree.Control(
        role: kAXTextFieldRole, subrole: kAXSearchFieldSubrole, protected: false, parent: "window")
    tree.links["system"] = "search"
    tree.selections["search"] = tree.selections["field"]
    let search = try #require(tree.editor())
    #expect(search.element == "search")
    #expect(search.canReplaceSelection)
    #expect(search.readiness(allowPaste: false) == "Spotlight search found. Dictation can type here.")
    tree.selections["search"] = EditorSelection(
        range: nil, enabled: true, editable: nil, writesSelection: nil, writesValue: nil, rangeOmitted: true)
    let masked = try #require(tree.editor())
    #expect(!masked.canReplaceSelection)
    #expect(masked.readiness(allowPaste: true) == "Spotlight search found. Dictation uses temporary paste.")
    #expect(masked.readiness(allowPaste: false).contains("Enable it in Privacy"))
    #expect(!search.state.allows(masked.state, sameElement: true))
    tree.selections["search"]?.rangeOmitted = false
    #expect(tree.failure() == .selection)
    tree.selections["search"] = EditorSelection(
        range: CFRange(), enabled: true, editable: false, writesSelection: false, writesValue: false)
    #expect(tree.failure() == .readOnly)
    tree.links["system"] = "other process"
    #expect(tree.failure() == .changed)
    tree.add("result", kAXButtonRole, parent: "window")
    tree.links["system"] = "result"
    #expect(tree.failure() == .focus)
    tree.add("result", kAXTextFieldRole, parent: "window", protected: true)
    guard case .secure = tree.resolve() else {
        Issue.record("A protected Spotlight target must block dictation")
        return
    }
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
        Delivery.manualResult(for: .unavailable(.focus), when: .manual)
            == .manual("Couldn’t verify the editor. Choose Copy, then paste at your cursor."))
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
