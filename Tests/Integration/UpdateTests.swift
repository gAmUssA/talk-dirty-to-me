#if STABLE_DISTRIBUTION
    import AppKit
    import CryptoKit
    import DictationKit
    import Sparkle
    import Testing

    private func fixtureKey() throws -> String {
        let seed = Data(0..<32)
        let signer = try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
        return signer.publicKey.rawRepresentation.base64EncodedString()
    }

    @Test func onlyStableBuildsWithACompleteSignedFeedConfigurationCanUpdate() throws {
        let key = try fixtureKey()
        var info = try UpdateConfiguration.settings(publicKey: key)
        #expect(try UpdateConfiguration.publicKey(in: [:]) == nil)
        #expect(info["SUEnableAutomaticChecks"] as? Bool == false)
        #expect(info["SUAllowsAutomaticUpdates"] as? Bool == false)
        #expect(info["SURequireSignedFeed"] as? Bool == true)
        #expect(info["SURequireFeedBundleIdentifier"] as? Bool == true)
        #expect(info["SUVerifyUpdateBeforeExtraction"] as? Bool == true)
        #expect(info["SUSignedFeedFailureExpirationInterval"] as? Int == 0)
        #expect(info["SUAllowsPackageUpdates"] as? Bool == false)
        #expect(info["SUAllowsKeyRotationBeforeExtraction"] as? Bool == false)
        #expect(info["SUEnableSystemProfiling"] as? Bool == false)
        info["CFBundleIdentifier"] = "com.gamov.TalkDirtyToMe"
        #expect(throws: UpdateConfiguration.Failure.self) { try UpdateConfiguration.publicKey(in: info) }
        info["CFBundleIdentifier"] = "io.gamov.TalkDirtyToMe"
        #expect(try UpdateConfiguration.publicKey(in: info) == key)
        for option in info.keys {
            var partial = info
            partial[option] = nil
            #expect(throws: UpdateConfiguration.Failure.self) { try UpdateConfiguration.publicKey(in: partial) }
        }
        info["SUFeedURL"] = "https://example.invalid/releases/appcast.xml"
        #expect(throws: UpdateConfiguration.Failure.self) { try UpdateConfiguration.publicKey(in: info) }
        for badKey in ["", "invalid", "YQ==", Data(repeating: 0, count: 32).base64EncodedString()] {
            #expect(throws: UpdateConfiguration.Failure.self) {
                try UpdateConfiguration.settings(publicKey: badKey)
            }
        }
    }

    @MainActor private func updateHost(_ fixture: GuideFixture) throws -> Bundle {
        let contents = fixture.root.appending(path: "Test.app/Contents")
        try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
        var info = try UpdateConfiguration.settings(publicKey: fixtureKey())
        info["CFBundleIdentifier"] = fixture.domain
        info["CFBundleName"] = "Updater Test"
        info["CFBundleVersion"] = "1"
        info["CFBundleShortVersionString"] = "0.1.0"
        info["CFBundlePackageType"] = "APPL"
        let plist = try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0)
        try plist.write(to: contents.appending(path: "Info.plist"))
        return try #require(Bundle(url: contents.deletingLastPathComponent()))
    }

    @MainActor @Test func updateMenusAndRelaunchRespectPendingDictation() throws {
        var output = DictationOutput()
        _ = output.feedback(for: Transcript("Проверь Swift"), outcome: .accessRequired)
        let fixture = try GuideFixture(output: output)
        defer { fixture.close() }
        let status = StatusMenu(coordinator: fixture.coordinator)
        defer { status.close() }
        #expect(try Updates.start(host: Bundle.main) { true } == nil)
        #expect(status.menu.item(withTitle: "Check for Updates…") == nil)
        let host = try updateHost(fixture)
        #expect(throws: UpdateConfiguration.Failure.self) { try Updates.start(host: host) { true } }
        let updates = Updates(host: host) { fixture.coordinator.readyForUpdate }
        let updater = updates.updater
        try updater.start()
        status.addUpdateCommands = updates.addCommands
        status.menuNeedsUpdate(status.menu)
        let automatic = try #require(status.menu.item(withTitle: "Automatically Check for Updates"))
        #expect(automatic.state == .off)
        #expect(!updater.automaticallyChecksForUpdates)
        #expect(!updater.automaticallyDownloadsUpdates)
        let index = status.menu.index(of: automatic)
        try #require(index >= 0)
        status.menu.performActionForItem(at: index)
        #expect(updater.automaticallyChecksForUpdates)
        #expect(updates.validateMenuItem(automatic))
        #expect(automatic.state == .on)
        status.menu.performActionForItem(at: index)
        #expect(!updater.automaticallyChecksForUpdates)
        #expect(updates.validateMenuItem(automatic))
        #expect(automatic.state == .off)
        #expect(
            updates.feedURLString(for: updater)
                == "https://github.com/gAmUssA/talk-dirty-to-me/releases/latest/download/appcast.xml")
        #expect(status.menu.item(withTitle: "Check for Updates…")?.isEnabled == false)
        #expect(!updates.updaterShouldRelaunchApplication(updater))
        #expect(throws: CancellationError.self) {
            try updates.updater(updater, mayPerform: .updatesInBackground)
        }
        fixture.coordinator.discardText()
        status.menuNeedsUpdate(status.menu)
        #expect(updates.updaterShouldRelaunchApplication(updater))
        #expect(status.menu.item(withTitle: "Check for Updates…")?.isEnabled == true)
        try updates.updater(updater, mayPerform: .updates)
    }
#endif
