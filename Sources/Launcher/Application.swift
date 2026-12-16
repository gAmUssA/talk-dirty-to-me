import AppKit
import DictationKit

@main
@MainActor
struct Application {
    static func main() {
        GigaAMRecognizer.disableLogging()
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = DictationCoordinator()
    private var started = false
    private var quitting = false
    private lazy var menu = StatusMenu(coordinator: coordinator)
    private lazy var panel = RecordingPanel(coordinator: coordinator) { [weak self] in
        self?.settings.show(.privacy)
    }
    private lazy var settings = SettingsWindow(coordinator: coordinator)

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if STABLE_DISTRIBUTION
            do {
                let updates = try Updates.start { [weak self] in
                    guard let self else { return false }
                    return !quitting && coordinator.readyForUpdate
                }
                menu.addUpdateCommands = updates?.addCommands
            } catch {
                FileHandle.standardError.write(Data("Updates disabled. Check the signed app configuration.\n".utf8))
            }
        #endif
        configureCommands()
        menu.openSettings = { [weak self] page in self?.settings.show(page) }
        let panel = self.panel
        coordinator.feedback.changed = { [weak self, weak panel] display in
            self?.menu.updateIcon(display)
            panel?.show(display)
        }
        coordinator.start()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(checkExpiry(_:)), name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(checkExpiry(_:)), name: .NSSystemClockDidChange, object: nil)
        started = true
        if let page = coordinator.preferences.launchPage {
            settings.show(page)
        } else if NSApp.isActive {
            settings.reopen()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard started, !quitting else { return }
        coordinator.history.checkExpiry()
        coordinator.refresh()
        if !coordinator.busy { settings.reopen() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows _: Bool) -> Bool {
        if started, !quitting { settings.reopen() }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard !quitting else { return .terminateLater }
        quitting = true
        do { try coordinator.close() } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
        }
        // The Metal backend requires all warm models to be freed before process teardown.
        Task {
            do { try await coordinator.history.finish() } catch {
                FileHandle.standardError.write(Data("History could not be closed cleanly.\n".utf8))
            }
            await coordinator.library.waitForUnload()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        menu.close()
    }

    private func configureCommands() {
        let bar = NSMenu()
        let commands = NSMenu()
        let main = bar.addItem(withTitle: "Talk Dirty to Me", action: nil, keyEquivalent: "")
        main.submenu = commands
        commands.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target =
            self
        menu.addUpdateCommands?(commands)
        commands.addItem(.separator())
        commands.addItem(
            withTitle: "Hide Talk Dirty to Me", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        commands.addItem(.separator())
        commands.addItem(
            withTitle: "Quit Talk Dirty to Me", action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        let edit = NSMenu(title: "Edit")
        bar.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let window = NSMenu(title: "Window")
        bar.addItem(withTitle: "Window", action: nil, keyEquivalent: "").submenu = window
        window.addItem(
            withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        window.addItem(
            withTitle: "Close Window", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(.separator())
        window.addItem(withTitle: "Talk Dirty to Me", action: #selector(reopenWindow), keyEquivalent: "0")
            .target = self
        NSApp.mainMenu = bar
    }

    @objc private func checkExpiry(_ notification: Notification) { coordinator.history.checkExpiry() }
    @objc private func showSettings() { settings.show(.dictation) }
    @objc private func reopenWindow() { settings.reopen() }
}
