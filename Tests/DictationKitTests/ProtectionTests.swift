import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@Test @MainActor func appKitReplacesASelectionWithoutReadingAnExternalDocument() throws {
    _ = NSApplication.shared
    let frame = NSRect(x: 0, y: 0, width: 320, height: 100)
    let window = NSWindow(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: false)
    let view = NSTextView(frame: frame)
    window.contentView = view
    view.string = "Перед [replace] after"
    view.setSelectedRange(NSRange(location: 6, length: 9))
    #expect(view.accessibilityRole()?.rawValue == kAXTextAreaRole)
    #expect(view.accessibilitySelectedText() == "[replace]")
    view.setAccessibilitySelectedText("проверь SwiftUI")
    #expect(view.string == "Перед проверь SwiftUI after")
    #expect(view.accessibilitySelectedTextRange() == NSRange(location: 21, length: 0))

    let secure = NSSecureTextField(frame: frame)
    window.contentView = secure
    let cell = try #require(secure.cell as? NSSecureTextFieldCell)
    let editor = ControlSnapshot(role: kAXTextAreaRole, subrole: nil, protected: false, parent: cell)
    let result = FieldProtection.assess(editor) { parent in
        guard let role = parent.accessibilityRole()?.rawValue else { return nil }
        return ControlSnapshot(
            role: role, subrole: parent.accessibilitySubrole()?.rawValue,
            protected: parent.isAccessibilityProtectedContent(), parent: nil)
    }
    #expect(result == .secure)
}

@Test func protectionRejectsAmbiguousAndCyclicChains() {
    let ordinary = ControlSnapshot(role: kAXTextAreaRole, subrole: nil, protected: false, parent: 1)
    let window = ControlSnapshot(role: kAXWindowRole, subrole: nil, protected: false, parent: 1)
    let password = ControlSnapshot(role: kAXGroupRole, subrole: nil, protected: true, parent: 1)
    #expect(FieldProtection.assess(ordinary) { _ in window } == .clear)
    #expect(FieldProtection.assess(ordinary) { _ in password } == .secure)
    #expect(FieldProtection.assess(ordinary) { _ in nil } == .unknown)
    #expect(FieldProtection.assess(ordinary) { _ in ordinary } == .unknown)
    let terminal = ControlSnapshot<Int>(role: kAXTextAreaRole, subrole: nil, protected: false, parent: nil)
    #expect(FieldProtection.assess(terminal) { _ in nil } == .clear)
}

@Test func accessibilityErrorsAreDistinctFromAnUnsupportedAttribute() throws {
    typealias Control = ControlSnapshot<AXUIElement>
    let role = kAXTextFieldRole as NSString
    let absent = NSNull()
    var unsupported = AXError.attributeUnsupported
    let none = try #require(AXValueCreate(.axError, &unsupported))
    var failed = AXError.cannotComplete
    let unavailable = try #require(AXValueCreate(.axError, &failed))
    let parent = AXUIElementCreateApplication(ProcessInfo.processInfo.processIdentifier)
    let decoded = try #require(Control.decode([role, absent, none, parent]))
    #expect(decoded.parent != nil)
    #expect(!decoded.secure)
    #expect(Control.decode([role, none, true as NSNumber, unavailable])?.secure == true)
    #expect(Control.decode([role, kAXSecureTextFieldSubrole as NSString, unavailable, absent])?.secure == true)
    #expect(Control.decode([role, none, false as NSNumber, none])?.secure == false)
    #expect(Control.decode([role, unavailable, absent, absent]) == nil)
    #expect(Control.decode([role, absent, unavailable, absent]) == nil)
    #expect(Control.decode([role, absent, absent, unavailable]) == nil)
    #expect(Control.decode([role, absent, absent, role]) == nil)
    #expect(Control.decode([role]) == nil)
}
