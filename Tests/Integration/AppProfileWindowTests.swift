import AppKit
import DictationKit
import Testing
import UniformTypeIdentifiers

private let sampleApp = "com.example.Fixture"

@MainActor @Test func manualSelectionPausesOnlyAfterASuccessfulChange() async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let controller = coordinator.preferences
    let store = PreferenceStore(fixture.defaults)
    try #require(controller.saveProfile(named: "Code"))
    let coding = try #require(controller.value.activeProfile)
    try #require(controller.assign(coding, to: sampleApp))
    controller.set(\.style, .clean)
    try #require(controller.saveProfile(named: "Mail"))
    let mail = try #require(controller.value.activeProfile)
    let before = controller.value
    #expect(before.profile(for: sampleApp) == coding)
    #expect(try store.load() == before)
    #expect(await coordinator.selectProfile(coding) == .needsModel)
    #expect(try store.load() == before)
    #expect(coordinator.library.recordingIssue(for: coding.speech, assigned: true)?.contains("pause") == true)
    #expect(controller.useProfile(mail))
    let paused = try store.load()
    #expect(!paused.usesAppProfiles)
    #expect(paused.appProfiles?.entries.first?.profile == coding.name)
    #expect(paused.activeProfile == mail)
    controller.set(\.usesAppProfiles, true)
    #expect(try store.load() == before)
    controller.removeProfile(coding)
    let remaining = try store.load()
    #expect(remaining.appProfiles == nil)
    #expect(remaining.activeProfile == mail)
    #expect(remaining.profiles?.entries == [mail])
    #expect(!controller.assign(coding, to: sampleApp))
    #expect(try store.load() == remaining)
    #expect(!coordinator.library.modifying)
    #expect(coordinator.library.installed.isEmpty)
}

@MainActor @Test func appProfileAssignmentsShareBusyAndRecoveryGuards() throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let controller = fixture.coordinator.preferences
    let store = PreferenceStore(fixture.defaults)
    try #require(controller.saveProfile(named: "Bilingual"))
    let selected = try #require(controller.value.activeProfile)
    let original = controller.value
    controller.didChange = { _, _ in throw DictationError.busy }
    #expect(!controller.assign(selected, to: sampleApp))
    #expect(controller.value == original)
    #expect(try store.load() == original)
    controller.didChange = nil
    try #require(controller.assign(selected, to: sampleApp))
    controller.didChange = { _, _ in throw DictationError.busy }
    #expect(!controller.useProfile(selected))
    controller.removeProfile(selected)
    #expect(try store.load().profile(for: sampleApp) == selected)
    controller.didChange = nil
    controller.reset()
    #expect(try store.load() == Preferences())
    let key = try #require(fixture.defaults.persistentDomain(forName: fixture.domain)?.keys.first)
    fixture.defaults.set("future data", forKey: key)
    let guarded = PreferencesController(store: store)
    #expect(guarded.needsReset)
    #expect(!guarded.assign(selected, to: sampleApp))
    guarded.removeProfile(selected)
    #expect(fixture.defaults.string(forKey: key) == "future data")
}

@MainActor @Test func assignedProfileNameStaysInTheRecordingPanel() throws {
    let feedback = Feedback()
    let reports = LastDictationReport()
    let id = UUID()
    let name = "PRIVATE profile"
    feedback.beginRecording(.delivery(.paste("PRIVATE editor")), profile: name)
    #expect(feedback.destinationLabel == "PRIVATE editor · Paste · PRIVATE profile")
    reports.begin(id, field: .terminal, model: .gigaamDev10K)
    feedback.present(.processing)
    #expect(feedback.destinationLabel == nil)
    reports.finish(id, elapsed: .seconds(1), direct: false, delivery: .pastePosted)
    reports.review(id, verification: .checkPaste, restorationFailed: false)
    let text = try #require(reports.current?.text)
    #expect(!text.contains("PRIVATE"))
    #expect(text.contains(SpeechEngine.gigaamDev10K.name))
    #expect(text.contains("Terminal pane"))
    feedback.beginRecording(.practice)
    #expect(feedback.destinationLabel == "Practice")
}

@MainActor @Test func appPickerAcceptsOnlyAnApplicationAndStoresOnlyItsIdentifier() throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let controller = fixture.coordinator.preferences
    try #require(controller.saveProfile(named: "Code"))
    let code = try #require(controller.value.activeProfile)
    let panel = AppProfilePicker.panel(for: code)
    #expect(panel.allowedContentTypes == [.applicationBundle])
    #expect(panel.canChooseFiles && !panel.canChooseDirectories && !panel.allowsMultipleSelection)
    #expect(panel.message.contains(code.name))
    let app = fixture.root.appending(path: "PRIVATE local editor.app", directoryHint: .isDirectory)
    let contents = app.appending(path: "Contents", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: contents, withIntermediateDirectories: true)
    AppProfilePicker.assign(code, app: contents, using: controller)
    #expect(controller.issue == AppProfiles.Failure.invalidApp.localizedDescription)
    #expect(controller.value.appProfiles == nil)
    let info = ["CFBundlePackageType": "APPL", "CFBundleIdentifier": sampleApp]
    try PropertyListEncoder().encode(info).write(to: contents.appending(path: "Info.plist"))
    AppProfilePicker.assign(code, app: app, using: controller)
    #expect(controller.issue == nil)
    #expect(controller.value.profile(for: sampleApp) == code)
    let stored = try PreferenceStore(fixture.defaults).load()
    #expect(stored == controller.value)
    let preferences = try JSONEncoder().encode(stored)
    let json = try #require(String(data: preferences, encoding: .utf8))
    #expect(!json.contains("PRIVATE"))
}

@MainActor @Test func appProfileMenuTogglesKeepTheManualDefaultAndRejectStaleActions() throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let controller = coordinator.preferences
    try #require(controller.saveProfile(named: "Chat"))
    let chat = try #require(controller.value.activeProfile)
    try #require(controller.assign(chat, to: sampleApp))
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let menu = try #require(status.menu.item(withTitle: "Profiles · Automatic")?.submenu)
    let pause = menu.indexOfItem(withTitle: "Pause App Profiles")
    try #require(pause >= 0)
    #expect(menu.item(withTitle: "Chat")?.state == .off)
    menu.performActionForItem(at: pause)
    let paused = try PreferenceStore(fixture.defaults).load()
    #expect(!paused.usesAppProfiles)
    #expect(paused.activeProfile == chat)
    #expect(paused.appProfiles?.entries.first?.profile == chat.name)
    menu.performActionForItem(at: pause)
    #expect(!controller.value.usesAppProfiles)
    status.menuNeedsUpdate(status.menu)
    let manual = try #require(status.menu.item(withTitle: "Profile · Chat")?.submenu)
    #expect(manual.item(withTitle: "Chat")?.state == .on)
    let resume = manual.indexOfItem(withTitle: "Resume App Profiles")
    try #require(resume >= 0)
    manual.performActionForItem(at: resume)
    #expect(try PreferenceStore(fixture.defaults).load().profile(for: sampleApp) == chat)
}

@MainActor @Test(arguments: [false, true])
func assignmentControlsPauseAndRemoveWithoutChangingDefaultSettings(_ dark: Bool) async throws {
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let controller = coordinator.preferences
    try #require(controller.selectBilingualSpeech())
    try #require(controller.saveProfile(named: "Chat"))
    let chat = try #require(controller.value.activeProfile)
    controller.set(\.speech, .gigaamDev10K)
    controller.set(\.style, .verbatim)
    try #require(controller.saveProfile(named: "Code"))
    let manual = controller.value
    let bundleID = "com.apple.TextEdit"
    try #require(controller.assign(chat, to: bundleID))
    fixture.settings.navigation.page = .profiles
    let window = fixture.settings.window
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    let view = try await showTestWindow(fixture)
    window.setContentSize(NSSize(width: 790, height: 870))
    try capture(view, name: dark ? "Assignments-dark" : "Assignments-light")
    #expect(control("profiles.assign.Code", in: view)?.accessibilityLabel?() == "Assign an app to Code")
    let entry = try #require(control("profiles.assignment.\(bundleID)", in: view))
    #expect(entry.isAccessibilityEnabled?() == true)
    let toggle = try #require(control("profiles.automatic", in: view) as? NSControl)
    try #require(toggle.isEnabled)
    toggle.performClick(nil)
    await Task.yield()
    #expect(!controller.value.usesAppProfiles)
    #expect(controller.value.appProfiles?.entries.count == 1)
    toggle.performClick(nil)
    await Task.yield()
    #expect(controller.value.profile(for: bundleID) == chat)
    try await switchProfile(entry) { controller.value.profile(for: bundleID) == manual.activeProfile }
    #expect(controller.value.profile(for: bundleID) == manual.activeProfile)
    try await pressTestButton("profiles.unassign.\(bundleID)", in: view)
    #expect(try PreferenceStore(fixture.defaults).load() == manual)
    #expect(control("profiles.automatic", in: view) == nil)
    #expect(!coordinator.library.modifying)
}

@MainActor private final class AppProfileMenuSelection: NSObject {
    @objc func chooseCode(_ event: Notification) {
        guard let menu = event.object as? NSMenu, menu.item(withTitle: "Chat") != nil,
            menu.item(withTitle: "Code") != nil
        else { return }
        DispatchQueue.main.async {
            let index = menu.indexOfItem(withTitle: "Code")
            menu.cancelTrackingWithoutAnimation()
            guard index >= 0 else {
                Issue.record("Missing profile choices")
                return
            }
            menu.performActionForItem(at: index)
        }
    }
}

@MainActor private func switchProfile(_ element: AnyObject, changed: () -> Bool) async throws {
    let center = NotificationCenter.default
    let observer = AppProfileMenuSelection()
    center.addObserver(
        observer, selector: #selector(AppProfileMenuSelection.chooseCode),
        name: NSMenu.didBeginTrackingNotification,
        object: nil)
    defer { center.removeObserver(observer) }
    try #require(element.accessibilityPerformPress?() == true)
    let deadline = ContinuousClock.now + .seconds(3)
    while !changed() && ContinuousClock.now < deadline { await Task.yield() }
    try #require(changed())
}
