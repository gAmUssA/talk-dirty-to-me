import AppKit
import DictationKit

@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let coordinator: DictationCoordinator
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    var openSettings: ((SettingsPage) -> Void)?

    init(coordinator: DictationCoordinator) {
        self.coordinator = coordinator
        super.init()
        menu.autoenablesItems = false
        menu.delegate = self
        menuNeedsUpdate(menu)
        item.menu = menu
        updateIcon(.hidden)
    }

    func updateIcon(_ display: Feedback.Display) {
        let icon: String
        let description: String
        switch display {
        case .preparing, .recording: (icon, description) = ("record.circle.fill", "Recording")
        case .processing: (icon, description) = ("ellipsis.circle", "Transcribing")
        case .copy, .accessRequired(copy: true, notice: _):
            (icon, description) = ("doc.on.doc", "Text ready to copy")
        default: (icon, description) = ("waveform", "Talk Dirty to Me")
        }
        let image = NSImage(systemSymbolName: icon, accessibilityDescription: description)
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = description
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        menu.removeAllItems()
        coordinator.preferences.refreshInsertion()
        let settings = coordinator.preferences.value
        let locked = coordinator.busy || coordinator.library.modifying
        switch coordinator.phase {
        case .idle:
            add("Start Dictation", #selector(toggle), symbol: "mic", enabled: !locked)
        case .preparing:
            label("Starting microphone…")
        case .recording:
            add("Finish Dictation", #selector(toggle), symbol: "stop.fill")
        case .processing:
            label("Transcribing…")
        }
        addCopyCommands(settings.copyLast)
        if coordinator.busy {
            add("Cancel Dictation", #selector(cancelRecording), symbol: "xmark")
        } else {
            let check = add("Check Editor", #selector(checkEditor), symbol: "text.cursor")
            check.toolTip = "Check the cursor and permissions without recording or typing."
        }
        label((settings.holdToTalk ? "Hold " : "Press ") + settings.shortcut.title)
        menu.addItem(.separator())
        label("Transcription Style")
        for style in TranscriptStyle.allCases {
            let entry = add(style.name, #selector(changeStyle), enabled: !locked)
            entry.representedObject = style.rawValue
            entry.state = style == settings.style ? .on : .off
        }
        menu.addItem(.separator())
        add(settings.speech.name + "…", #selector(models), symbol: "cpu")
        add("Setup Guide…", #selector(setup), symbol: "sparkles")
        add("Settings…", #selector(settingsWindow), key: ",", symbol: "gearshape")
        menu.addItem(.separator())
        add("Quit Talk Dirty to Me", #selector(quit), key: "q")
    }

    private func addCopyCommands(_ shortcut: CopyLastShortcut?) {
        guard !coordinator.busy else { return }
        if coordinator.canCopy {
            let copy = add("Copy Text", #selector(copyText), symbol: "doc.on.doc")
            copy.toolTip = shortcutHint(shortcut)
            add("Discard Text", #selector(discardText), symbol: "xmark")
        } else if shortcut != nil {
            let copy = add(
                "Copy Last Dictation", #selector(copyLatest), symbol: "doc.on.doc",
                enabled: coordinator.last.available)
            copy.toolTip = shortcutHint(shortcut)
        }
        if coordinator.last.available {
            add("Clear Last Dictation", #selector(clearLatest), symbol: "eraser")
        }
    }

    private func shortcutHint(_ shortcut: CopyLastShortcut?) -> String? {
        guard let shortcut, shortcut != .menuOnly else { return nil }
        return "Copy with \(shortcut.title)"
    }

    private func label(_ title: String) {
        let label = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        label.isEnabled = false
        menu.addItem(label)
    }

    @discardableResult
    private func add(
        _ title: String, _ selector: Selector, key: String = "",
        symbol: String? = nil, enabled: Bool = true
    ) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: selector, keyEquivalent: key)
        entry.target = self
        entry.isEnabled = enabled
        if let symbol { entry.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) }
        menu.addItem(entry)
        return entry
    }

    @objc private func toggle() { coordinator.handle(.toggle) }
    @objc private func checkEditor() { coordinator.checkEditor() }
    @objc private func cancelRecording() { coordinator.discard() }
    @objc private func discardText() { coordinator.discardText() }
    @objc private func copyText() { coordinator.copy() }
    @objc private func copyLatest() { coordinator.copyLatest() }
    @objc private func clearLatest() { coordinator.last.clear() }
    @objc private func settingsWindow() { openSettings?(.dictation) }
    @objc private func setup() { openSettings?(.setup) }
    @objc private func models() { openSettings?(.models) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func changeStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = TranscriptStyle(rawValue: raw) else {
            return
        }
        coordinator.preferences.set(\.style, style)
    }

    func close() { NSStatusBar.system.removeStatusItem(item) }
}
