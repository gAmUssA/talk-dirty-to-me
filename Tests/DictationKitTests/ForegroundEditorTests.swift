import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@Test func systemFocusCanCatchUpOnlyToAnAlreadyIdentifiedEditorInTheSameWindow() {
    var tree = AccessibilityTree()
    for start in [nil, "window"] {
        #expect(tree.resolve().confirmsFocus(from: start, to: "field"))
        #expect(!tree.resolve().confirmsFocus(from: start, to: "other"))
    }
    #expect(tree.resolve().confirmsFocus(from: "field", to: "field"))
    #expect(!tree.resolve().confirmsFocus(from: "other", to: "field"))
    #expect(!tree.resolve().confirmsFocus(from: "field", to: nil))
    #expect(!tree.resolve().confirmsFocus(from: "field", to: "window"))
    tree.add("field", kAXTextFieldRole, parent: nil)
    #expect(!tree.resolve().confirmsFocus(from: nil, to: "field"))
    tree.add("field", kAXTextAreaRole, parent: "window")
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
    for host in [EditorProcess.Host.spotlight, .terminal] {
        tree.host = host
        #expect(tree.editor() != nil)
        #expect(!tree.resolve().confirmsFocus(from: nil, to: "field"))
    }
    tree.links = [:]
    #expect(!tree.resolve().confirmsFocus(from: nil, to: "field"))
}

@Test func missingSelectionStillRequiresWindowOwnershipAndConsistentFocus() {
    var tree = AccessibilityTree()
    let omitted = EditorSelection(
        range: nil, enabled: true, editable: true, writesSelection: true, writesValue: nil, rangeOmitted: true)
    tree.selections["field"] = omitted
    tree.links["system"] = "window"
    #expect(tree.failure() == .selection)
    #expect(tree.editor() == nil)
    tree.window = "other"
    #expect(tree.failure() == .changed)
    tree.window = "window"
    tree.links["system"] = "second"
    tree.add("second", kAXTextAreaRole, parent: "window")
    tree.selections["second"] = omitted
    #expect(tree.failure() == .changed)
    tree.add("second", kAXSecureTextFieldSubrole, parent: "window")
    #expect(tree.resolve().diagnostic(allowPaste: true) == .protectedField)
    tree.links["system"] = nil
    for (role, parent) in [(kAXTextFieldRole, nil as String?), (kAXGroupRole, "window")] {
        tree.add("field", role, parent: parent)
        guard case .unavailable(.selection) = tree.resolve() else {
            Issue.record("A custom editor or a missing window must never start a wait")
            continue
        }
    }
}

@MainActor
private final class FocusReplies {
    let fixture = LocalEditor()
    let process = NSRunningApplication.current
    let app = AXUIElementCreateApplication(getpid())
    let field: AXUIElement
    var calls = 0

    init() throws {
        fixture.focus(NSTextView(frame: fixture.bounds))
        field = try #require(fixture.service.capture().editableElement)
    }

    func inspect(
        _ replies: [AXError], enabled: Bool = true, front: Bool = true, ownPID: pid_t = -1,
        focus: AXUIElement? = nil, application: AXUIElement? = nil
    ) -> ForegroundEditor.Focus? {
        calls = 0
        return ForegroundEditor.readFocus(
            front: process, ownPID: ownPID, recoverBusyRead: enabled, stillFront: { front },
            read: { key, value in
                defer { calls += 1 }
                guard calls < replies.count else {
                    Issue.record("Additional query outside the requested focus read")
                    return .failure
                }
                let result = replies[calls]
                if result == .success {
                    value = key == kAXFocusedUIElementAttribute ? focus ?? field : application ?? app
                }
                return result
            })
    }
}

extension TextInsertionService.Destination {
    fileprivate var editableElement: AXUIElement? {
        if case .editable(let target) = self { return target.editor.element }
        return nil
    }
}

@Test @MainActor func aBusyFocusQueryNeedsTwoSuccessfulOwnerLinksAndOnlyOneRetry() throws {
    let session = try FocusReplies()
    defer { session.fixture.close() }
    for sequence in [[AXError.cannotComplete, .success, .success], [.success, .cannotComplete, .success]] {
        let recovered = try #require(session.inspect(sequence))
        #expect(recovered.owner.pid == getpid())
        #expect(recovered.element == session.field)
        #expect(session.calls == 3)
    }
    #expect(session.inspect([.success, .success])?.owner.pid == getpid())
    #expect(session.calls == 2)
    #expect(session.inspect([.cannotComplete, .success, .cannotComplete]) == nil)
    #expect(session.inspect([.cannotComplete, .success, .noValue]) == nil)
    #expect(session.inspect([.cannotComplete, .success, .success], focus: session.app) == nil)
    #expect(session.inspect([.cannotComplete, .success, .success], application: session.field) == nil)
    for status in [AXError.cannotComplete, .invalidUIElement, .noValue, .attributeUnsupported, .failure] {
        #expect(session.inspect([.cannotComplete, status]) == nil)
        #expect(session.calls == 2)
    }
    #expect(session.inspect([.cannotComplete], enabled: false) == nil)
    #expect(session.inspect([.cannotComplete], front: false) == nil)
    #expect(session.inspect([.cannotComplete], ownPID: getpid()) == nil)
    #expect(session.inspect([.success, .success], front: false) == nil)
    for status in [AXError.apiDisabled, .failure, .invalidUIElement] {
        #expect(session.inspect([status]) == nil)
        #expect(session.calls == 1)
    }
}

@Test @MainActor func theChromeWakeRequestOnlyChecksTheAppRoleWhenFocusIsMissing() throws {
    let session = try FocusReplies()
    defer { session.fixture.close() }
    #expect(ForegroundEditor.prepareChrome(app: session.app, focus: nil))
    #expect(ForegroundEditor.prepareChrome(app: session.app, focus: session.app))
    #expect(!ForegroundEditor.prepareChrome(app: session.field, focus: nil))
    #expect(ForegroundEditor.prepareChrome(app: session.field, focus: session.app))
}

@Test func aFocusedContainerCanUseItsOwnWindowsExplicitFocusLink() throws {
    for role in [kAXGroupRole, kAXScrollAreaRole, kAXSplitGroupRole, "AXWebArea"] {
        var tree = AccessibilityTree()
        tree.add("container", role, parent: "window")
        tree.add("field", kAXTextAreaRole, parent: "container")
        tree.selections["container"] = EditorSelection(
            range: nil, enabled: true, editable: nil, writesSelection: nil, writesValue: nil)
        tree.links = ["app": "container", "window": "field"]
        for system in [nil, "container", "window"] {
            tree.links["system"] = system
            let found = try #require(tree.editor())
            #expect(found.element == "field")
            #expect(found.window == "window")
        }
        tree.links["system"] = "container"
        tree.links["container"] = "container"
        #expect(tree.failure() == .focus)
        tree.links["container"] = nil
        tree.links["window"] = "other process"
        #expect(tree.failure() == .changed)
        tree.links["window"] = "field"
        tree.window = "different"
        #expect(tree.failure() == .changed)
        tree.window = "window"
        tree.add("field", kAXTextAreaRole, parent: "window")
        #expect(tree.failure() == .changed)
        tree.add("field", kAXSecureTextFieldSubrole, parent: "container")
        #expect(tree.resolve().diagnostic(allowPaste: true) == .protectedField)
    }
}

@Test func aWindowLinkCannotOverrideAnExplicitTargetOrAnotherHostsRules() {
    var tree = AccessibilityTree()
    tree.add("container", kAXScrollAreaRole, parent: "window")
    tree.add("field", kAXTextAreaRole, parent: "container")
    tree.links = ["app": "container", "window": "field"]
    for host in [EditorProcess.Host.terminal, .spotlight] {
        tree.host = host
        #expect(tree.failure() == .focus)
    }
    tree.host = .editor
    tree.add("button", kAXButtonRole, parent: "container")
    tree.links["app"] = "button"
    #expect(tree.failure() == .focus)
    tree.links["app"] = "container"
    tree.links["container"] = "button"
    #expect(tree.failure() == .focus)
    tree.links["container"] = nil
    tree.links["system"] = "button"
    #expect(tree.editor() == nil)
    tree.links["system"] = nil
    tree.links["window"] = nil
    #expect(tree.failure() == .focus)
}

@Test func failedLinksNeverCountAsOmittedAndKnownProtectionStillWins() {
    var tree = AccessibilityTree()
    tree.add("wrapper", kAXScrollAreaRole, parent: "window")
    tree.add("field", kAXTextAreaRole, parent: "wrapper")
    tree.links = ["app": "wrapper", "window": "field"]
    for source in ["wrapper", "app", "system", "window"] {
        tree.failedLinks = [source]
        #expect(tree.failure() == .inaccessible)
    }
    tree.failedLinks = []
    tree.failedWindow = true
    #expect(tree.failure() == .inaccessible)
    tree.links["app"] = nil
    #expect(tree.failure() == .inaccessible)
    tree.failedWindow = false
    tree.failedLinks = ["window"]
    #expect(tree.failure() == .inaccessible)
    tree.failedLinks = ["app"]
    tree.links["system"] = "field"
    #expect(tree.failure() == .inaccessible)
    tree.host = .spotlight
    #expect(tree.editor()?.element == "field")
    tree.host = .editor
    tree.add("field", kAXSecureTextFieldSubrole, parent: "wrapper")
    #expect(tree.resolve().diagnostic(allowPaste: true) == .protectedField)
}
