import ApplicationServices
import Testing

@testable import DictationKit

private func chatGPTTree(windowDepth: Int = 35, web: Bool = true) -> AccessibilityTree {
    var tree = AccessibilityTree()
    tree.host = EditorProcess(pid: 77, bundleID: "com.openai.codex").host
    tree.links["system"] = "field"
    tree.webClasses = ["ProseMirror", "ProseMirror-focused"]
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: true)
    tree.add("field", kAXTextAreaRole, parent: "1")
    for level in 1..<windowDepth {
        let role =
            switch windowDepth - level {
            case 8 where web: "AXWebArea"
            case 7: kAXScrollAreaRole
            default: kAXGroupRole
            }
        tree.add(String(level), role, parent: level + 1 == windowDepth ? "window" : String(level + 1))
    }
    return tree
}

@Test(arguments: [33, 35, 64])
func chatGPTComposerRequiresTheFullPathToItsWindow(_ depth: Int) throws {
    var tree = chatGPTTree(windowDepth: depth)
    let check = tree.resolve().diagnostic(allowPaste: true)
    #expect(check == .ready(.web, .paste, rangeOmitted: false, secureInput: false))
    let editor = try #require(tree.editor())
    #expect(editor.element == "field")
    #expect(editor.window == "window")
    #expect(editor.method(allowPaste: true) == .paste)
    #expect(editor.method(allowPaste: false) == .copy)
    tree.failedLinks.insert("app")
    #expect(tree.failure() == .inaccessible)
    tree.failedLinks.remove("app")
    tree.window = "second"
    #expect(tree.failure() == .changed)
    tree.window = "window"
    let lastGroup = String(depth - 1)
    tree.add(lastGroup, kAXGroupRole, parent: "other process")
    #expect(tree.failure() == .inaccessible)
    tree.add(lastGroup, kAXGroupRole, parent: "19")
    #expect(tree.failure() == .inaccessible)
    tree.controls[lastGroup] = nil
    #expect(tree.failure() == .inaccessible)
}

@Test func chatGPTChecksProtectionEvenBeyondTheUsualParentLimit() {
    for level in [33, 49, 64] {
        var tree = chatGPTTree(windowDepth: 64)
        let id = level == 64 ? "window" : String(level)
        tree.add(id, level == 64 ? kAXWindowRole : kAXGroupRole, parent: nil, protected: true)
        #expect(tree.resolve().diagnostic(allowPaste: true) == .protectedField)
    }
}

@Test func chatGPTDepthAllowanceNeverAuthorizesAnUnknownDestination() {
    #expect(chatGPTTree(windowDepth: 65).failure() == .inaccessible)
    #expect(chatGPTTree(web: false).failure() == .inaccessible)
    var tree = chatGPTTree()
    tree.add("34", kAXGroupRole, parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("34", kAXApplicationRole, parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree.add("12", kAXGroupRole, parent: nil)
    #expect(tree.failure() == .inaccessible)
    tree = chatGPTTree()
    tree.add("field", kAXTextFieldRole, parent: "1")
    #expect(tree.failure() == .inaccessible)
    for other in ["com.openai.codex.helper", "com.openai.chat", "com.google.Chrome", "com.apple.TextEdit"] {
        var otherTree = chatGPTTree()
        otherTree.host = EditorProcess(pid: 77, bundleID: other).host
        #expect(otherTree.failure() == .inaccessible)
    }
}
