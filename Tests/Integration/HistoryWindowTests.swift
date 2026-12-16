import AppKit
import DictationKit
import Testing

@MainActor private func refreshHistory(_ history: DictationHistory, in view: NSView) async {
    await history.waitForUpdates()
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
}

@MainActor private func searchHistory(_ query: String, in view: NSView) async throws {
    try await pressTestButton("history.find", in: view)
    let field = try #require(editableTextFields(view).first)
    try #require(view.window?.makeFirstResponder(field) == true)
    let editor = try #require(field.currentEditor() as? NSTextView)
    editor.insertText(query, replacementRange: NSRange(location: 0, length: editor.string.utf16.count))
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
}

@MainActor private func selectPeriod(_ id: String, from current: Int, to index: Int, in view: NSView) async throws {
    let element = try #require(control(id, in: view))
    let picker = try #require((element as? NSCell)?.controlView as? NSSegmentedControl)
    try #require(picker.segmentCount == 3)
    #expect(picker.selectedSegment == current)
    try #require(picker.isEnabled(forSegment: index))
    picker.selectedSegment = index
    try #require(picker.sendAction(picker.action, to: picker.target))
    await Task.yield()
    view.layoutSubtreeIfNeeded()
}

@MainActor private func historyShortcut(_ key: String, in view: NSView) async throws {
    let window = try #require(view.window)
    let event = try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: key == "f" ? .command : [],
            timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: key,
            charactersIgnoringModifiers: key, isARepeat: false, keyCode: key == "f" ? 3 : 53))
    try #require(window.performKeyEquivalent(with: event))
    await Task.yield()
    view.layoutSubtreeIfNeeded()
}

@MainActor @Test func historyFindAndEscapeWorkWithoutGlobalKeyEvents() async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.enable(.day)
    await history.waitForUpdates()
    history.remember("Save this", receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    fixture.settings.navigation.page = .history
    let view = try await showTestWindow(fixture)
    let field = try #require(editableTextFields(view).first)
    try #require(view.window?.makeFirstResponder(nil) == true)
    try await historyShortcut("f", in: view)
    let editor = try #require(field.currentEditor() as? NSTextView)
    #expect(view.window?.firstResponder === editor)
    try await pressTestButton("history.clear", in: view)
    try #require(control("history.confirm", in: view) != nil)
    try await historyShortcut("\u{1B}", in: view)
    #expect(control("history.confirm", in: view) == nil)
    #expect(history.matching("").map(\.text) == ["Save this"])
    try await history.finish()
}

@MainActor @Test func historyWindowRequiresConsentAndSupportsPauseAndErasure() async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    let view = try await showTestWindow(fixture)
    try await pressTestButton("sidebar.History", in: view)
    #expect(fixture.settings.navigation.page == .history)
    #expect(history.archive == nil)
    try capture(view, name: "History-Off-Minimum")
    try await selectPeriod("history.period", from: 1, to: 0, in: view)
    try await selectPeriod("history.period", from: 0, to: 1, in: view)
    try await pressTestButton("history.enable", in: view)
    await refreshHistory(history, in: view)
    #expect(history.archive?.retention == .day)
    #expect(history.archive?.entries.isEmpty == true)
    #expect(control("history.clear", in: view)?.isAccessibilityEnabled?() == false)
    #expect(control("history.empty", in: view) != nil)
    try capture(view, name: "History-Empty")
    try await pressTestButton("history.pause", in: view)
    await refreshHistory(history, in: view)
    #expect(history.archive?.paused == true)
    try capture(view, name: "History-Paused")
    let status = StatusMenu(coordinator: fixture.coordinator)
    defer { status.close() }
    #expect(status.menu.item(withTitle: "History…")?.subtitle == "Saving paused")
    try await pressTestButton("history.pause", in: view)
    await refreshHistory(history, in: view)
    #expect(history.archive?.paused == false)
    history.remember("Example", receipt: history.receipt(for: UUID()))
    await refreshHistory(history, in: view)
    try await pressTestButton("history.disable", in: view)
    try await pressTestButton("history.cancel", in: view)
    #expect(history.archive?.entries.count == 1)
    try await pressTestButton("history.disable", in: view)
    try await pressTestButton("history.confirm", in: view)
    await refreshHistory(history, in: view)
    #expect(control("history.enable", in: view) != nil)
    #expect(history.archive == nil)
    #expect(!FileManager.default.fileExists(atPath: sample.root.appending(path: "History/archive").path))
    #expect(fixture.coordinator.preferences.value.copyLast == nil)
    try await history.finish()
}

@MainActor @Test(arguments: ["light", "dark"])
func historySearchAndCopyWorkInTheMinimumWindow(_ theme: String) async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.enable(.week)
    await history.waitForUpdates()
    let phrase = "Проверь pull request и пришли мне ссылку."
    history.remember(phrase, receipt: history.receipt(for: UUID()))
    sample.time.addTimeInterval(90)
    history.remember("I’ll bring the slides to the studio.", receipt: history.receipt(for: UUID()))
    sample.time.addTimeInterval(60)
    let long =
        "Давай обновим README для разработчиков. Добавь пример с Kafka Connect и проверь все команды. "
        + "Отправь ссылку перед докладом на конференции."
    history.remember(long, receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    let settings = fixture.settings
    settings.window.appearance = NSAppearance(named: theme == "dark" ? .darkAqua : .aqua)
    settings.navigation.page = .history
    let view = try await showTestWindow(fixture)
    try capture(view, name: "History-Saved-\(theme)")
    #expect(view.bounds.size == NSSize(width: 725, height: 550))
    try await pressTestButton("history.expand", in: view)
    try await pressTestButton("history.expand", in: view)
    try await searchHistory("КОНФЕРЕНЦИИ", in: view)
    try capture(view, name: "History-Tail-\(theme)")
    try await pressTestButton("history.copy", in: view)
    #expect(sample.board.string(forType: .string) == long)
    try await searchHistory("PULL", in: view)
    try capture(view, name: "History-Filtered-\(theme)")
    try await pressTestButton("history.copy", in: view)
    #expect(sample.board.string(forType: .string) == phrase)
    #expect(!fixture.coordinator.last.available)
    #expect(history.matching("").count == 3)
    try await pressTestButton("history.delete", in: view)
    try await pressTestButton("history.confirm", in: view)
    await refreshHistory(history, in: view)
    #expect(history.matching("pull").isEmpty)
    #expect(history.matching("").count == 2)
    try await searchHistory("no results", in: view)
    #expect(control("history.copy", in: view) == nil)
    #expect(control("history.noMatches", in: view) != nil)
    try capture(view, name: "History-NoMatches-\(theme)")
    try await pressTestButton("history.reset", in: view)
    try #require(control("history.copy", in: view) != nil)
    try await verifyClearAll(history: history, in: view)
    #expect(sample.board.string(forType: .string) == phrase)
    try await history.finish()
}

@MainActor @Test func historyExcerptsRevealMatchesAndOfferExpansionOnlyForHiddenText() async throws {
    let fixture = HistoryFixture()
    defer { fixture.cleanup() }
    let history = fixture.history
    history.enable(.hour)
    await history.waitForUpdates()
    let short = String(repeating: "🎙", count: 112) + " Café"
    let long = String(repeating: "Проверь ", count: 32) + "OK"
    let lines = "line 1\nline 2\nline 3\nline 4"
    for text in [short, long, lines] {
        history.remember(text, receipt: history.receipt(for: UUID()))
    }
    await history.waitForUpdates()
    let small = try #require(history.matching("cafe").first)
    let full = HistoryExcerpt(entry: small, query: "cafe", expanded: false)
    #expect(!full.canExpand)
    #expect(String(full.content.characters) == short)
    let big = try #require(history.matching("OK").first)
    let head = HistoryExcerpt(entry: big, query: "", expanded: false)
    #expect(head.canExpand)
    #expect(String(head.content.characters).hasSuffix("…"))
    let tail = HistoryExcerpt(entry: big, query: "ok", expanded: false)
    #expect(tail.canExpand)
    #expect(String(tail.content.characters).hasSuffix("OK"))
    let expanded = HistoryExcerpt(entry: big, query: "ok", expanded: true)
    #expect(String(expanded.content.characters) == long)
    let entire = HistoryExcerpt(entry: big, query: long, expanded: false)
    #expect(!entire.canExpand)
    #expect(String(entire.content.characters) == long)
    let multiple = try #require(history.matching("line").first)
    let folded = HistoryExcerpt(entry: multiple, query: "line", expanded: false)
    #expect(folded.canExpand)
    #expect(!folded.content.characters.contains("\n"))
    let original = HistoryExcerpt(entry: multiple, query: "line", expanded: true)
    #expect(String(original.content.characters) == lines)
    try await history.finish()
}

@MainActor @Test func historyWaitsForTheOtherWriterAndRecoversWithoutLosingText() async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let writer = sample.makeHistory()
    writer.enable(.week)
    await writer.waitForUpdates()
    writer.remember("On this Mac", receipt: writer.receipt(for: UUID()))
    await writer.waitForUpdates()
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.load()
    await history.waitForUpdates()
    fixture.settings.navigation.page = .history
    let view = try await showTestWindow(fixture)
    #expect(history.failure == .inUse)
    #expect(history.receipt(for: UUID()) == nil)
    #expect(control("history.disable", in: view) == nil)
    #expect(control("history.copy", in: view) == nil)
    try capture(view, name: "History-Busy")
    try await writer.finish()
    try await pressTestButton("history.retry", in: view)
    await refreshHistory(history, in: view)
    #expect(history.failure == nil)
    #expect(history.matching("").map(\.text) == ["On this Mac"])
    #expect(control("history.copy", in: view) != nil)
    try await history.finish()
}

@MainActor @Test func historyAsksBeforeShorteningRetentionAndHonorsCancellation() async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.enable(.week)
    await history.waitForUpdates()
    history.remember("Now two days old", receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    sample.time.addTimeInterval(2 * 86_400)
    fixture.settings.navigation.page = .history
    let view = try await showTestWindow(fixture)
    for action in ["cancel", "confirm"] {
        try await selectPeriod("history.retention", from: 2, to: 1, in: view)
        await refreshHistory(history, in: view)
        try capture(view, name: "History-Retention-\(action)")
        #expect(history.archive?.retention == .week)
        #expect(history.matching("").count == 1)
        try await pressTestButton("history.\(action)", in: view)
        await refreshHistory(history, in: view)
    }
    #expect(history.archive?.retention == .day)
    #expect(history.matching("").isEmpty)
    try await selectPeriod("history.retention", from: 1, to: 2, in: view)
    await refreshHistory(history, in: view)
    #expect(history.archive?.retention == .week)
    #expect(history.matching("").isEmpty)
    try await history.finish()
}

@MainActor private func verifyClearAll(history: DictationHistory, in view: NSView) async throws {
    try await searchHistory("slides", in: view)
    try await pressTestButton("history.clear", in: view)
    try capture(view, name: "History-Clear")
    try await pressTestButton("history.cancel", in: view)
    #expect(history.matching("").count == 2)
    try await pressTestButton("history.clear", in: view)
    try await pressTestButton("history.confirm", in: view)
    await refreshHistory(history, in: view)
    #expect(history.archive?.entries.isEmpty == true)
    #expect(history.archive?.retention == .week)
}

@MainActor @Test func openingHistoryFromPrivacyAndTheMenuNeverPutsTextInTheMenu() async throws {
    NSApplication.shared.finishLaunching()
    let sample = HistoryFixture()
    defer { sample.cleanup() }
    let fixture = try GuideFixture(checkInsertion: { true }, historyFixture: sample)
    defer { fixture.close() }
    let history = sample.history
    history.enable(.hour)
    await history.waitForUpdates()
    history.remember("Sensitive example", receipt: history.receipt(for: UUID()))
    await history.waitForUpdates()
    let settings = fixture.settings
    settings.navigation.page = .privacy
    let view = try await showTestWindow(fixture)
    try await pressTestButton("privacy.history", in: view)
    #expect(settings.navigation.page == .history)
    settings.window.performClose(nil)
    #expect(settings.navigation.page == .overview)
    let status = StatusMenu(coordinator: fixture.coordinator)
    defer { status.close() }
    status.openSettings = { settings.navigation.page = $0 }
    for item in status.menu.items {
        #expect(!item.title.contains("Sensitive"))
        #expect(item.subtitle?.contains("Sensitive") != true)
    }
    let index = status.menu.indexOfItem(withTitle: "History…")
    try #require(index >= 0)
    status.menu.performActionForItem(at: index)
    #expect(settings.navigation.page == .history)
    #expect(sample.board.string(forType: .string) == nil)
    try await history.finish()
}
