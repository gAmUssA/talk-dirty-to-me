import AppKit
import Testing

@MainActor func showTestWindow(_ fixture: GuideFixture) async throws -> NSView {
    NSApplication.shared.finishLaunching()
    let window = fixture.settings.window
    let view = try #require(window.contentView)
    window.setContentSize(window.contentMinSize)
    window.orderFront(nil)
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)
    await Task.yield()
    await fixture.coordinator.library.refreshLocal()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    return view
}

@MainActor func pressTestButton(_ id: String, in view: NSView) async throws {
    let button = try #require(control(id, in: view), "Missing \(id)")
    try #require(button.isAccessibilityEnabled?() == true, "Disabled \(id)")
    try #require(button.accessibilityPerformPress?() == true, "Couldn’t press \(id)")
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
}

@MainActor func editableTextFields(_ root: NSView) -> [NSTextField] {
    if let field = root as? NSTextField, field.isEditable { return [field] }
    return root.subviews.flatMap { editableTextFields($0) }
}
