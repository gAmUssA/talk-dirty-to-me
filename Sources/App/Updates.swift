#if STABLE_DISTRIBUTION
    import AppKit
    import Sparkle

    @MainActor
    final class Updates: NSObject, SPUUpdaterDelegate, NSMenuItemValidation {
        private let canInterrupt: () -> Bool
        private let host: Bundle
        private(set) lazy var updater = SPUUpdater(
            hostBundle: host, applicationBundle: host,
            userDriver: SPUStandardUserDriver(hostBundle: host, delegate: nil), delegate: self)

        static func start(host: Bundle = .main, canInterrupt: @escaping () -> Bool) throws -> Updates? {
            guard try UpdateConfiguration.publicKey(in: host.infoDictionary ?? [:]) != nil else { return nil }
            let updates = Updates(host: host, canInterrupt: canInterrupt)
            try updates.updater.start()
            return updates
        }

        init(host: Bundle, canInterrupt: @escaping () -> Bool) {
            self.host = host
            self.canInterrupt = canInterrupt
        }

        func addCommands(to menu: NSMenu) {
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
            if menuItem.action == #selector(toggleChecks) {
                menuItem.state = updater.automaticallyChecksForUpdates ? .on : .off
                return true
            }
            return canInterrupt() && updater.canCheckForUpdates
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
