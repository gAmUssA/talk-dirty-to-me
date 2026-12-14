import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    let navigation = SettingsNavigation()
    let window: NSWindow

    init(coordinator: DictationCoordinator) {
        let view = SettingsView(coordinator: coordinator, navigation: navigation)
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 790, height: 610),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        super.init()
        window.delegate = self
        window.title = "Talk Dirty to Me"
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.contentViewController = NSHostingController(rootView: view)
        window.contentMinSize = NSSize(width: 725, height: 550)
        window.setContentSize(NSSize(width: 790, height: 610))
        window.center()
        navigation.closeWindow = { [weak window] in window?.close() }
        navigation.leavePractice = { [weak coordinator] in coordinator?.leavePractice() }
        coordinator.focusedSetup = { [weak self] in
            guard let self, window.isKeyWindow, navigation.page == .setup else { return nil }
            return navigation.step
        }
    }

    func show(_ page: SettingsPage) {
        if page == .setup {
            navigation.openGuide()
        } else {
            navigation.page = page
        }
        reopen()
        NSApp.activate()
    }

    func reopen() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    func windowDidResignKey(_ notification: Notification) { navigation.leavePractice?() }
    func windowWillClose(_ notification: Notification) { navigation.leavePractice?() }
}
