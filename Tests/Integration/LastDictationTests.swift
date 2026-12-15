import AppKit
import DictationKit
import SwiftUI
import Testing

@MainActor @Test func copyLastExpiresWithoutExtendingOnCopyOrRestart() throws {
    var time = Duration.zero
    let history = LastDictation(enabled: true, now: { time })
    history.remember("First", consent: history.consent)
    time = .seconds(90)
    history.remember("Second", consent: history.consent)
    let consent = try #require(history.consent)
    time = .seconds(689)
    var received: [String] = []
    #expect(history.available)
    let copied = try history.copy { received.append($0) }
    #expect(copied)
    #expect(received == ["Second"])
    time = .seconds(690)
    #expect(!history.available)
    let expired = try history.copy { received.append($0) }
    #expect(!expired)
    #expect(received == ["Second"])
    #expect(!LastDictation(enabled: true, now: { time }).available)
    history.remember("Delayed third", consent: consent)
    #expect(history.available)
    history.clear()
}

@MainActor @Test func optInIsNotRetroactiveAndARevokedReceiptCannotResurrectText() throws {
    let slot = LastDictation(enabled: false, now: { .zero })
    #expect(slot.consent == nil)
    slot.remember("Disabled", consent: nil)
    #expect(!slot.available)
    slot.setEnabled(true)
    slot.remember("Previous", consent: nil)
    #expect(!slot.available)
    let consent = try #require(slot.consent)
    slot.remember("Allowed", consent: consent)
    #expect(slot.available)
    slot.setEnabled(true)
    #expect(slot.available)
    slot.clear()
    #expect(!slot.available)
    slot.remember("Late", consent: consent)
    #expect(!slot.available)
    let next = try #require(slot.consent)
    slot.remember("Next", consent: next)
    #expect(slot.available)
    slot.setEnabled(false)
    #expect(!slot.available)
    slot.setEnabled(true)
    slot.remember("Delayed again", consent: next)
    slot.remember("", consent: slot.consent)
    #expect(!slot.available)
}

@MainActor @Test func failedCopyDoesNotConsumeOrArchiveUnconfirmedText() throws {
    enum WriteError: Error { case failed }
    let slot = LastDictation(enabled: true, now: { .zero })
    slot.remember("First", consent: slot.consent)
    #expect(throws: WriteError.failed) {
        _ = try slot.copy { _ in throw WriteError.failed }
    }
    #expect(slot.available)
    var output = DictationOutput()
    _ = output.reviewPaste(Transcript("Second"), issue: .checkPaste, terminalPane: true, consent: slot.consent)
    let request = UUID()
    #expect(output.start(request, practice: false) { .manual })
    let busy = try output.copyPending { _ in Issue.record("Cannot copy while recording") }
    #expect(busy == nil)
    output.end(request, display: .hidden)
    #expect(throws: WriteError.failed) {
        _ = try output.copyPending { _ in throw WriteError.failed }
    }
    var recovered = ""
    let copied = try slot.copy { recovered = $0 }
    #expect(copied)
    #expect(recovered == "First")
    #expect(output.pending == "Second")
    let pending = try #require(try output.copyPending { recovered = $0 })
    #expect(recovered == "Second")
    slot.remember(pending.text, consent: pending.consent)
    let latest = try slot.copy { recovered = $0 }
    #expect(latest)
    #expect(recovered == "Second")
    slot.clear()
}

@MainActor @Test func copyLastGivesPendingTextPriorityOnlyWhenEnabled() throws {
    let domain = "copy-command-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let settings = PreferencesController(store: PreferenceStore(defaults), checkInsertion: { false })
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    for choice in [nil, CopyLastShortcut.menuOnly] {
        settings.set(\.copyLast, choice)
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        var output = DictationOutput()
        _ = output.reviewPaste(Transcript("Check first"), issue: .checkPaste, terminalPane: true)
        let coordinator = DictationCoordinator(
            preferences: settings, library: ModelLibrary(location: ModelLocation(base: root)),
            output: output, insertion: TextInsertionService(pasteboard: board))
        coordinator.last.remember("Previous", consent: coordinator.last.consent)
        coordinator.copyLatest()
        if choice == nil {
            #expect(board.string(forType: .string) == nil)
            #expect(coordinator.canCopy)
            coordinator.copy()
            #expect(!coordinator.last.available)
        } else {
            #expect(board.string(forType: .string) == "Check first")
            #expect(!coordinator.canCopy)
            coordinator.copyLatest()
            #expect(board.string(forType: .string) == "Previous")
        }
        try coordinator.close()
    }
}

@MainActor @Test func menuRecoversOnlyOnRequestAndClearLeavesTheClipboardAlone() throws {
    _ = NSApplication.shared
    let domain = "last-menu-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let settings = PreferencesController(store: PreferenceStore(defaults), checkInsertion: { false })
    settings.set(\.copyLast, .controlOptionC)
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let insertion = TextInsertionService(pasteboard: board)
    let coordinator = DictationCoordinator(preferences: settings, library: library, insertion: insertion)
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let menu = status.menu
    #expect(menu.item(withTitle: "Copy Last Dictation")?.isEnabled == false)
    coordinator.last.remember("Проверь Swift", consent: coordinator.last.consent)
    status.menuNeedsUpdate(menu)
    #expect(board.string(forType: .string) == nil)
    #expect(menu.item(withTitle: "Copy Last Dictation")?.toolTip == "Copy with ⌃⌥ C")
    let copy = menu.indexOfItem(withTitle: "Copy Last Dictation")
    try #require(copy >= 0)
    menu.performActionForItem(at: copy)
    #expect(board.string(forType: .string) == "Проверь Swift")
    let clear = menu.indexOfItem(withTitle: "Clear Last Dictation")
    try #require(clear >= 0)
    menu.performActionForItem(at: clear)
    #expect(!coordinator.last.available)
    #expect(board.string(forType: .string) == "Проверь Swift")
    let saved = try #require(defaults.data(forKey: "dictation.preferences"))
    let json = try #require(String(data: saved, encoding: .utf8))
    #expect(!json.contains("Swift"))
    let host = NSHostingView(rootView: PrivacySettings(preferences: settings))
    host.sizingOptions = []
    host.frame = NSRect(x: 0, y: 0, width: 605, height: 610)
    try capture(host, name: "CopyLast-Settings")
    try coordinator.close()
    #expect(coordinator.last.consent == nil)
}
