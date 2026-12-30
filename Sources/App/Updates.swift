#if STABLE_DISTRIBUTION
    import AppKit
    import Sparkle

    @MainActor
    final class Updates: NSObject, SPUUpdaterDelegate, NSMenuItemValidation {
        private let canInterrupt: () -> Bool
        private let host: Bundle
        private let notesURL: URL?
        private let openURL: (URL) -> Bool
        private let showAlert: (NSAlert) -> Void
        private(set) lazy var updater = SPUUpdater(
            hostBundle: host, applicationBundle: host,
            userDriver: SPUStandardUserDriver(hostBundle: host, delegate: nil), delegate: self)

        static func start(host: Bundle = .main, canInterrupt: @escaping () -> Bool) throws -> Updates? {
            guard try UpdateConfiguration.publicKey(in: host.infoDictionary ?? [:]) != nil else { return nil }
            let updates = Updates(host: host, canInterrupt: canInterrupt)
            try updates.updater.start()
            return updates
        }

        init(
            host: Bundle, openURL: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) },
            showAlert: @escaping (NSAlert) -> Void = { $0.runModal() }, canInterrupt: @escaping () -> Bool
        ) {
            self.host = host
            let version = host.infoDictionary?["CFBundleShortVersionString"] as? String
            notesURL = version.flatMap(Self.releaseNotesURL)
            self.openURL = openURL
            self.showAlert = showAlert
            self.canInterrupt = canInterrupt
        }

        // Match require_version in scripts/release-lib.sh. The latest tag may describe a newer app.
        static func releaseNotesURL(for version: String) -> URL? {
            let parts = version.split(separator: ".", omittingEmptySubsequences: false)
            guard parts.count == 3, version != "0.0.0",
                parts.allSatisfy({ $0.wholeMatch(of: /0|[1-9][0-9]{0,3}/) != nil })
            else { return nil }
            return URL(string: "\(UpdateConfiguration.releases)/tag/v\(version)")
        }

        func addCommands(to menu: NSMenu) {
            if notesURL != nil {
                let notes = menu.addItem(withTitle: "What’s New…", action: #selector(showNotes), keyEquivalent: "")
                notes.target = self
                notes.toolTip = "Open the GitHub release notes for this version in your browser."
                notes.isEnabled = validateMenuItem(notes)
            }
            let check = menu.addItem(
                withTitle: "Check for Updates…", action: #selector(checkNow), keyEquivalent: "")
            check.target = self
            check.isEnabled = validateMenuItem(check)
            let automatic = menu.addItem(
                withTitle: "Automatically Check for Updates", action: #selector(toggleChecks), keyEquivalent: "")
            automatic.target = self
            automatic.toolTip = "Check GitHub for new versions. You choose when to download and install."
            automatic.isEnabled = validateMenuItem(automatic)
        }

        func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
            if menuItem.action == #selector(showNotes) { return canInterrupt() && notesURL != nil }
            if menuItem.action == #selector(toggleChecks) {
                menuItem.state = updater.automaticallyChecksForUpdates ? .on : .off
                return true
            }
            return canInterrupt() && updater.canCheckForUpdates
        }

        @objc private func showNotes() {
            guard canInterrupt(), let notesURL, !openURL(notesURL) else { return }
            let alert = NSAlert()
            alert.messageText = "Couldn’t open What’s New"
            alert.informativeText = "Open this page in your browser.\n\n\(notesURL.absoluteString)"
            showAlert(alert)
        }

        @objc private func checkNow() {
            guard canInterrupt(), updater.canCheckForUpdates else { return }
            updater.checkForUpdates()
        }

        @objc private func toggleChecks() {
            updater.automaticallyChecksForUpdates.toggle()
        }

        func feedURLString(for updater: SPUUpdater) -> String? { UpdateConfiguration.feed }

        func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
            guard canInterrupt() else { throw CancellationError() }
        }

        func updaterShouldRelaunchApplication(_ updater: SPUUpdater) -> Bool { canInterrupt() }
    }
#endif
