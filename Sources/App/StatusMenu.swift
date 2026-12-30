import AppKit
import DictationKit

@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let coordinator: DictationCoordinator
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    var openSettings: ((SettingsPage) -> Void)?
    var addUpdateCommands: ((NSMenu) -> Void)?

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
            addRecordingLanguage()
        case .processing:
            label("Transcribing…")
        }
        addCopyCommands(settings.copyLast)
        let history = add("History…", #selector(openHistory), symbol: "clock.arrow.circlepath")
        if coordinator.history.failure != nil {
            history.subtitle = "Saving stopped. Open History to retry."
        } else if coordinator.history.archive?.paused == true {
            history.subtitle = "Saving paused"
        }
        if coordinator.busy {
            add("Cancel Dictation", #selector(cancelRecording), symbol: "xmark")
        } else {
            addEditorCommands()
        }
        label((settings.holdToTalk ? "Hold " : "Press ") + settings.shortcut.title)
        menu.addItem(.separator())
        addProfiles(settings, locked: locked || coordinator.preferences.needsReset)
        addSavedLanguage(settings, locked: locked)
        label(settings.usesAppProfiles ? "Default Transcription Style" : "Transcription Style")
        for style in TranscriptStyle.allCases {
            let entry = add(style.name, #selector(changeStyle), enabled: !locked)
            entry.representedObject = style.rawValue
            entry.state = style == settings.style ? .on : .off
        }
        menu.addItem(.separator())
        add(settings.speech.name + "…", #selector(models), symbol: "cpu")
        add("Setup Guide…", #selector(setup), symbol: "sparkles")
        add("Settings…", #selector(settingsWindow), key: ",", symbol: "gearshape")
        addUpdateCommands?(menu)
        menu.addItem(.separator())
        add("Quit Talk Dirty to Me", #selector(quit), key: "q")
    }

    private func addEditorCommands() {
        let last = coordinator.reports.current
        let report = add(
            "Last Dictation Report…", #selector(reviewDictation), symbol: "doc.text.magnifyingglass",
            enabled: last != nil)
        report.representedObject = last?.id
        report.subtitle = last?.title
        report.toolTip = "See what happened on the last dictation. No dictated text or app names."
        let enabled = coordinator.canCheckEditor
        let check = add("Check Editor", #selector(checkEditor), symbol: "text.cursor", enabled: enabled)
        check.toolTip = "Check the cursor and permissions without recording or typing."
        guard let review = coordinator.feedback.editorReview else { return }
        let title = review.expanded ? "Hide Report" : "Review Report"
        add(title, #selector(toggleReport), symbol: "doc.text", enabled: enabled).representedObject = review.id
        if review.expanded {
            let copy = add("Copy Editor Report", #selector(copyReport), symbol: "doc.on.doc", enabled: enabled)
            copy.representedObject = review.id
            copy.toolTip = review.copyNotice
        }
        add("Dismiss Editor Check", #selector(dismissEditor), symbol: "xmark").representedObject = review.id
    }

    @objc private func reviewDictation(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID, coordinator.reports.current?.id == id,
            !coordinator.busy
        else { return }
        openSettings?(.overview)
        coordinator.reports.present(id)
    }

    @objc private func toggleReport(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID, coordinator.canCheckEditor else { return }
        coordinator.feedback.toggleReport(id)
    }

    @objc private func copyReport(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        coordinator.copyEditorReport(id)
    }

    @objc private func dismissEditor(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        coordinator.feedback.dismissEditor(id)
    }

    private func addProfiles(_ settings: Preferences, locked: Bool) {
        let action = #selector(manageProfiles)
        let icon = "slider.horizontal.3"
        guard let profiles = settings.profiles else {
            add("Profiles…", action, symbol: icon)
            return
        }
        let picker = NSMenu()
        picker.autoenablesItems = false
        let active = settings.activeProfile
        let title =
            settings.usesAppProfiles ? "Profiles · Automatic" : active.map { "Profile · \($0.name)" } ?? "Profiles"
        let parent = add(title, action, symbol: icon)
        parent.submenu = picker
        if let rules = settings.appProfiles {
            let label = rules.enabled ? "Pause App Profiles" : "Resume App Profiles"
            let toggle = picker.addItem(withTitle: label, action: #selector(toggleAppProfiles), keyEquivalent: "")
            toggle.target = self
            toggle.isEnabled = !locked
            toggle.representedObject = rules
            toggle.subtitle =
                rules.enabled ? "Choose a profile below to use it everywhere." : "Keep your assignments."
            picker.addItem(.separator())
        }
        for entry in profiles.entries {
            let item = picker.addItem(withTitle: entry.name, action: #selector(selectProfile), keyEquivalent: "")
            item.target = self
            item.representedObject = entry
            item.state = active == entry && !settings.usesAppProfiles ? .on : .off
            item.isEnabled = !locked
            let library = coordinator.library
            item.subtitle = library.ready(entry.speech) ? entry.summary : entry.unavailable(in: library)
        }
        picker.addItem(.separator())
        picker.addItem(withTitle: "Manage Profiles…", action: action, keyEquivalent: "").target = self
    }

    @objc private func toggleAppProfiles(_ item: NSMenuItem) {
        let preferences = coordinator.preferences
        guard !coordinator.busy, !coordinator.library.modifying, let rules = item.representedObject as? AppProfiles,
            preferences.value.appProfiles == rules
        else { return }
        preferences.set(\.usesAppProfiles, !rules.enabled)
    }

    @objc private func manageProfiles() { openSettings?(.profiles) }
    @objc private func openHistory() { openSettings?(.history) }

    @objc private func selectProfile(_ item: NSMenuItem) {
        guard let entry = item.representedObject as? DictationProfile else { return }
        Task { [weak self] in
            guard let self else { return }
            switch await coordinator.selectProfile(entry) {
            case .selected: break
            case .needsModel: openSettings?(.storage)
            case .unavailable:
                if !coordinator.busy && coordinator.preferences.issue != nil { openSettings?(.profiles) }
            }
        }
    }

    private func addCopyCommands(_ shortcut: CopyLastShortcut?) {
        guard !coordinator.busy else { return }
        if coordinator.canCopy {
            let copy = add("Copy Text", #selector(copyText), symbol: "doc.on.doc")
            copy.toolTip = shortcutHint(shortcut)
            copy.subtitle = coordinator.output.pasteReminder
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

extension StatusMenu {
    private func addSavedLanguage(_ settings: Preferences, locked: Bool) {
        if coordinator.phase == .idle, settings.speech.languages.contains(.keyboard) {
            addLanguageMenu(
                settings.usesAppProfiles ? "Default Language" : "Language",
                choices: settings.speech.languages, selected: settings.language,
                target: .saved(settings.speech, settings.language),
                enabled: !locked && !coordinator.preferences.needsReset)
        }
    }

    private func addRecordingLanguage() {
        if let language = coordinator.recordingLanguage {
            addLanguageMenu(
                "This Recording", choices: language.choices, selected: language.selected,
                target: .recording(language.request))
        }
    }

    private enum LanguageTarget {
        case recording(UUID)
        case saved(SpeechEngine, SpeechLanguage)
    }

    private struct LanguageAction {
        let choice: SpeechLanguage
        let target: LanguageTarget
    }

    private func addLanguageMenu(
        _ title: String, choices: [SpeechLanguage], selected: SpeechLanguage,
        target: LanguageTarget, enabled: Bool = true
    ) {
        let name = selected == .keyboard ? "Keyboard" : selected.name
        let parent = add("\(title) · \(name)", #selector(models), symbol: "globe", enabled: enabled)
        let picker = NSMenu()
        picker.autoenablesItems = false
        parent.submenu = picker
        for choice in choices {
            let item = picker.addItem(withTitle: choice.name, action: #selector(selectLanguage), keyEquivalent: "")
            item.target = self
            item.representedObject = LanguageAction(choice: choice, target: target)
            item.state = choice == selected ? .on : .off
            item.isEnabled = enabled
        }
    }

    @objc private func selectLanguage(_ item: NSMenuItem) {
        guard let action = item.representedObject as? LanguageAction else { return }
        switch action.target {
        case .recording(let request):
            coordinator.chooseLanguage(action.choice, for: request)
        case .saved(let engine, let previous):
            let preferences = coordinator.preferences
            guard !coordinator.busy, !coordinator.library.modifying, !preferences.needsReset,
                preferences.value.speech == engine, preferences.value.language == previous
            else { return }
            preferences.set(\.language, action.choice)
        }
    }
}
