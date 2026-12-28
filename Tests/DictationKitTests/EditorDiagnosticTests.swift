import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

private typealias Result = FocusResult<String>

private func inspect(_ result: Result, secureInput: Bool) -> Result {
    .checkingSecureInput({ secureInput }, inspect: { _ in result })
}

@Test func diagnosticPredictsDeliveryWithoutLosingSecureInputOrTheEditorKind() {
    typealias Method = EditorDiagnostic.Method
    typealias Field = EditorDiagnostic.Field
    let hosts: [(String, Field)] = [
        ("com.superlogical.rex", .terminal),
        ("com.apple.Safari", .web),
        ("com.anthropic.claudefordesktop", .web),
        ("com.google.Chrome", .web),
        ("com.brave.Browser", .web),
        ("ru.keepcoder.Telegram", .textArea),
        ("com.apple.Notes", .textArea)
    ]
    for (bundle, field) in hosts {
        var tree = AccessibilityTree()
        tree.host = EditorProcess(pid: 77, bundleID: bundle).host
        let web = field == .web
        let omit = field == .terminal
        let method: Method = web || omit ? .paste : .insert
        if web { tree.add("web", "AXWebArea", parent: "window") }
        tree.controls["field"] = .init(
            role: kAXTextAreaRole, subrole: "Private detail", protected: false, parent: web ? "web" : "window")
        tree.selections["field"] = EditorSelection(
            range: omit ? nil : CFRange(location: 52367, length: 472), enabled: true, editable: true,
            writesSelection: true, writesValue: nil, rangeOmitted: omit)
        for active in [false, true] {
            let focus = inspect(tree.resolve(), secureInput: active)
            for paste in [false, true] {
                let expected: Method = method == .paste && !paste ? .copy : method
                #expect(
                    focus.diagnostic(allowPaste: paste)
                        == .ready(field, expected, rangeOmitted: omit, secureInput: active))
            }
        }
    }
}

@Test func diagnosticRecognizesSearchAndCustomFieldsWithoutExposingRawRoles() {
    let fields: [(String, EditorDiagnostic.Field)] = [
        (kAXTextFieldRole, .textField), (kAXSearchFieldSubrole, .search), (kAXComboBoxRole, .comboBox),
        (kAXGroupRole, .custom), ("AXWebArea", .custom)
    ]
    var tree = AccessibilityTree()
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
    for (role, kind) in fields {
        tree.add("field", role, parent: "window")
        #expect(
            tree.resolve().diagnostic(allowPaste: false)
                == .ready(kind, .insert, rangeOmitted: false, secureInput: false))
    }
    tree.controls["field"] = .init(
        role: kAXTextFieldRole, subrole: kAXSearchFieldSubrole, protected: false, parent: "window")
    #expect(
        tree.resolve().diagnostic(allowPaste: false)
            == .ready(.search, .insert, rangeOmitted: false, secureInput: false))
    tree.add("field", "Private role", parent: "window")
    #expect(tree.resolve().diagnostic(allowPaste: true) == .unavailable(.focus))
}

@Test func diagnosticHonorsProtectionAndInvalidSelectionEvenWithAnOptimisticControl() {
    func diagnostic(protected: Bool, selection: CFRange?) -> EditorDiagnostic {
        let state = FieldState(
            pid: 77, role: kAXTextFieldRole, subrole: nil, selection: selection, protected: protected)
        let editor = FocusedEditor(element: "field", window: "window", state: state, canReplaceSelection: true)
        return inspect(.found(editor), secureInput: true).diagnostic(allowPaste: true)
    }
    #expect(diagnostic(protected: true, selection: CFRange()) == .protectedField)
    #expect(diagnostic(protected: false, selection: nil) == .unverified(.unavailable(.selection)))
    #expect(
        diagnostic(protected: false, selection: CFRange())
            == .ready(.textField, .insert, rangeOmitted: false, secureInput: true))
}

@Test func diagnosticKeepsTheFailureUnderSecureInputWithoutAuthorizingAnEdit() {
    for issue in [EditorIssue.accessibility, .focus, .selection, .readOnly, .changed, .inaccessible] {
        let problem = Result.unavailable(issue)
        #expect(inspect(problem, secureInput: false).diagnostic(allowPaste: false) == .unavailable(issue))
        let blocked = inspect(problem, secureInput: true)
        #expect(blocked.diagnostic(allowPaste: true) == .unverified(.unavailable(issue)))
        guard case .unverifiedSecureInput = blocked else {
            Issue.record("The diagnostic must not turn a block into a manual fallback.")
            continue
        }
    }

    var tree = AccessibilityTree()
    tree.add("field", kAXTextAreaRole, parent: nil)
    #expect(inspect(tree.resolve(), secureInput: true).diagnostic(allowPaste: true) == .unverified(.window))
    tree.add("field", "AXWebArea", parent: "window")
    tree.selections["field"] = EditorSelection(
        range: CFRange(), enabled: true, editable: true, writesSelection: true, writesValue: nil)
    #expect(inspect(tree.resolve(), secureInput: true).diagnostic(allowPaste: true) == .unverified(.nonstandard))
    tree.add("window", kAXWindowRole, parent: nil, protected: true)
    for active in [false, true] {
        #expect(inspect(tree.resolve(), secureInput: active).diagnostic(allowPaste: true) == .protectedField)
    }
}

@Test func changeDuringInspectionHasItsOwnExplanation() {
    var flag = false
    let changed = Result.checkingSecureInput(
        { flag },
        inspect: { _ in
            flag = true
            return AccessibilityTree().resolve()
        })
    #expect(changed.diagnostic(allowPaste: true) == .unverified(.signalChanged))
    let midCheck = Result.checkingSecureInput({ true }, inspect: { _ in .unverifiedSecureInput(.signalChanged) })
    #expect(midCheck.diagnostic(allowPaste: true) == .unverified(.signalChanged))
}

@MainActor @Test func checkingUsesOneReadAndNeverWritesOrRetainsAnOwnerOnFailure() throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    try #require(board.setString("Do not copy me", forType: .string))
    let generation = board.changeCount
    let state = FieldState(
        pid: getpid(), role: kAXTextAreaRole, subrole: "Sensitive detail", selection: CFRange(),
        protected: false, host: .terminal)
    let editor = FocusedEditor(
        element: AXUIElementCreateApplication(getpid()), window: AXUIElementCreateSystemWide(),
        state: state, canReplaceSelection: true)
    var reads = 0
    let service = TextInsertionService(
        board: board, post: { _, _ in Issue.record("Unexpected keystroke") },
        foreground: {
            reads += 1
            switch reads {
            case 1: return .found(editor)
            case 2: return .secure
            case 3: return .unavailable(.changed)
            default: return .unverifiedSecureInput(.unavailable(.selection))
            }
        })
    let first = service.inspectEditor(allowPaste: true)
    #expect(first.diagnostic == .ready(.terminal, .paste, rangeOmitted: false, secureInput: false))
    #expect(reads == 1)
    let expected: [EditorDiagnostic] = [
        .protectedField, .unavailable(.changed), .unverified(.unavailable(.selection))
    ]
    for reason in expected {
        let check = service.inspectEditor(allowPaste: false)
        #expect(check.diagnostic == reason)
        #expect(check.application == nil)
    }
    #expect(reads == 4)
    #expect(board.changeCount == generation)
    #expect(!service.pasteInFlight)
}
