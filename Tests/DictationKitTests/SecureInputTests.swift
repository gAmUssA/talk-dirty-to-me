import ApplicationServices
import Foundation
import Testing

@testable import DictationKit

private typealias Focus = FocusResult<String>

private func observe(_ result: Focus, active: Bool = true, during: Bool? = nil, end: Bool? = nil) -> Focus {
    var value = active
    return .checkingSecureInput(
        { value },
        inspect: { changed in
            value = during ?? active
            if changed() { return .unverifiedSecureInput(.signalChanged) }
            value = end ?? active
            return result
        })
}

@Test func aSessionWideSecureInputFlagDoesNotMeanEveryFocusedEditorIsProtected() {
    for (bundle, role) in [
        ("com.superlogical.rex", kAXTextAreaRole), ("com.apple.Safari", kAXTextFieldRole),
        ("ru.keepcoder.Telegram", kAXTextAreaRole), ("com.apple.Notes", kAXTextAreaRole),
        ("com.apple.Spotlight", kAXSearchFieldSubrole)
    ] {
        var tree = AccessibilityTree()
        tree.host = EditorProcess(pid: 77, bundleID: bundle).host
        tree.links["system"] = "field"
        tree.add("field", role, parent: "window")
        tree.selections["field"] = EditorSelection(
            range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
        guard case .found(let editor) = observe(tree.resolve()) else {
            Issue.record("A verified ordinary control in \(bundle) was blocked")
            continue
        }
        #expect(editor.element == "field")
        #expect(editor.window == "window")
        #expect(editor.secureInputActive)
        #expect(editor.state.terminalPane == (bundle == "com.superlogical.rex"))
    }
}

@Test func systemWideProtectionNeverClearsAnActualProtectedControlOrAncestor() {
    var tree = AccessibilityTree()
    tree.links["system"] = "field"
    for location in ["field", "parent", "window"] {
        tree.add("field", kAXTextAreaRole, parent: "parent", protected: location == "field")
        tree.add("parent", kAXGroupRole, parent: "window", protected: location == "parent")
        tree.add("window", kAXWindowRole, parent: nil, protected: location == "window")
        for active in [false, true] {
            guard case .secure = observe(tree.resolve(), active: active) else {
                Issue.record("Missing protected \(location)")
                continue
            }
        }
    }
    tree = AccessibilityTree()
    tree.add("password", kAXSecureTextFieldSubrole, parent: "window")
    tree.links["system"] = "password"
    guard case .secure = observe(tree.resolve()) else {
        Issue.record("A conflicting secure focus must take priority")
        return
    }
}

@Test func theSystemSignalRequiresACompleteWindowPathAndAStandardEditor() {
    var tree = AccessibilityTree()
    tree.add("field", kAXTextAreaRole, parent: nil)
    let noWindow = tree.resolve()
    tree.add("field", "AXWebArea", parent: "window")
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
    let webContainer = tree.resolve()
    for focus in [noWindow, webContainer] {
        guard case .found(let editor) = observe(focus, active: false) else {
            Issue.record("An ordinary editor should retain its existing behavior")
            continue
        }
        #expect(!editor.secureInputActive)
        guard case .unverifiedSecureInput = observe(focus) else {
            Issue.record("Insufficient evidence under Secure Input")
            continue
        }
    }
    for issue in [EditorIssue.accessibility, .inaccessible, .readOnly, .selection, .changed, .focus] {
        guard case .unverifiedSecureInput = observe(.unavailable(issue)),
            case .unavailable(issue) = observe(.unavailable(issue), active: false)
        else {
            Issue.record("Unexpected protection decision for \(issue)")
            continue
        }
    }
}

@Test func aChangeDuringEitherFocusReadStopsTheAttempt() {
    let ordinary = AccessibilityTree().resolve()
    for initial in [false, true] {
        for result in [
            observe(ordinary, active: initial, during: !initial),
            observe(ordinary, active: initial, end: !initial)
        ] {
            guard case .unverifiedSecureInput = result else {
                Issue.record("Secure Input changed during inspection")
                continue
            }
        }
    }
}

@Test func aWritableSelectionAloneCannotOverrideAReadOnlyWebInput() {
    var tree = AccessibilityTree()
    tree.add("web", "AXWebArea", parent: "window")
    for role in [kAXTextFieldRole, kAXTextAreaRole] {
        tree.add("field", role, parent: "web")
        tree.selections["field"] = EditorSelection(
            range: CFRange(), enabled: true, editable: nil, writesSelection: true, writesValue: false)
        #expect(tree.failure() == .readOnly)
        guard case .unverifiedSecureInput = observe(tree.resolve()) else {
            Issue.record("A read-only web field cannot be verified under Secure Input")
            continue
        }
        tree.add("field", role, parent: "window")
        #expect(tree.editor()?.canReplaceSelection == true)
        tree.add("field", role, parent: "web")
        for (editable, value) in [(nil as Bool?, true), (true, false)] {
            tree.selections["field"] = EditorSelection(
                range: CFRange(), enabled: true, editable: editable, writesSelection: true, writesValue: value)
            #expect(tree.editor()?.canReplaceSelection == true)
        }
    }
}
