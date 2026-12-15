import AppKit
import DictationKit
import SwiftUI
import Testing

@Test func vocabularyUsesTheSameRecognizedWordsForEveryProvider() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let provider = LocalEngines(store: ModelStore(root: root, catalog: try ModelCatalog()))
    let processor = TranscriptProcessor(provider: provider)
    let source = "проверь кубернетес и grpc"
    var settings = Preferences()
    settings.vocabulary = try Vocabulary([.init("Kubernetes", heardAs: "кубернетес"), .init("gRPC")])
    for engine in SpeechEngine.allCases {
        settings.speech = engine
        settings.style = .verbatim
        #expect(try await processor.process(source, settings: settings) == Transcript(source))
        settings.style = .natural
        let natural = try await processor.process(source, settings: settings)
        #expect(natural.beforeVocabulary == "Проверь кубернетес и grpc.")
        #expect(natural.text == "Проверь Kubernetes и gRPC.")
        let unchanged = try await processor.process("нет совпадений", settings: settings)
        #expect(unchanged == Transcript("Нет совпадений."))
    }
    settings.style = .clean
    settings.text = .qwen
    let fallback = try await processor.process(source, settings: settings)
    #expect(fallback.outcome == .fallback)
    #expect(fallback.text == source)
    #expect(fallback.beforeVocabulary == nil)
    settings.text = .none
    #expect(try await processor.process(source, settings: settings) == Transcript(source))
    settings.style = .natural
    await #expect(throws: DictationError.silence) { try await processor.process("  ", settings: settings) }
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await processor.process(source, settings: settings)
    }
    await #expect(throws: CancellationError.self) { try await task.value }
}

@MainActor @Test func vocabularyEditsRequireAnExplicitSuccessfulSave() throws {
    let domain = "spelling-drafts-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let preferences = PreferencesController(store: store, checkInsertion: { false })
    var draft = SpellingDraft()
    draft.spelling = "gRPC"
    draft.heardAs = "джи ар пи си"
    let first = try draft.updating(nil)
    #expect(try store.load().vocabulary == nil)
    #expect(preferences.saveVocabulary(first))
    preferences.enableVocabulary(false)
    let saved = try #require(try store.load().vocabulary)
    #expect(!saved.enabled)
    let original = try #require(saved.entries.first)
    var edit = SpellingDraft(original)
    edit.heardAs = "джи эр пи си"
    #expect(try store.load().vocabulary?.entries.first?.heardAs == "джи ар пи си")
    let modified = try edit.updating(saved)
    #expect(preferences.saveVocabulary(modified))
    #expect(try store.load().vocabulary?.entries.first?.heardAs == "джи эр пи си")
    #expect(try store.load().vocabulary?.enabled == false)
    #expect(throws: Vocabulary.Failure.missing) { try edit.updating(modified) }
    #expect(!preferences.removeSpelling(original))
    #expect(preferences.issue != nil)
    preferences.enableVocabulary(true)
    #expect(try store.load().vocabulary?.enabled == true)
    var another = SpellingDraft()
    another.spelling = "SwiftUI"
    let next = try another.updating(preferences.value.vocabulary)
    #expect(preferences.saveVocabulary(next))
    #expect(preferences.removeSpelling(try #require(modified.entries.first)))
    #expect(try store.load().vocabulary?.entries.map(\.spelling) == ["SwiftUI"])
    #expect(preferences.saveVocabulary(nil))
    #expect(try store.load().vocabulary == nil)
}

@MainActor private func showWordsWindow(_ fixture: GuideFixture) async throws -> NSView {
    let window = fixture.settings.window
    let view = try #require(window.contentView)
    window.setContentSize(window.contentMinSize)
    window.orderFront(nil)
    let app = AXUIElementCreateApplication(getpid())
    var windows: CFTypeRef?
    try #require(AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &windows) == .success)
    await Task.yield()
    await fixture.coordinator.library.refreshLocal()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
    return view
}

@MainActor private func pressWordButton(_ id: String, in view: NSView) async throws {
    let button = try #require(control(id, in: view), "Missing \(id)")
    try #require(button.isAccessibilityEnabled?() == true, "Disabled \(id)")
    try #require(button.accessibilityPerformPress?() == true, "Couldn’t press \(id)")
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    view.displayIfNeeded()
}

@MainActor private func wordsFields(_ root: NSView) -> [NSTextField] {
    if let field = root as? NSTextField, field.isEditable { return [field] }
    return root.subviews.flatMap { wordsFields($0) }
}

@MainActor @Test func vocabularyExamplePreviewsBeforeSavingAndCanBeRemoved() async throws {
    NSApplication.shared.finishLaunching()
    let fixture = try GuideFixture(checkInsertion: { false })
    defer { fixture.close() }
    let navigation = fixture.settings.navigation
    navigation.page = .vocabulary
    let view = try await showWordsWindow(fixture)
    let store = PreferenceStore(fixture.defaults)
    try await pressWordButton("words.example", in: view)
    try capture(view, name: "Words-Draft")
    let result = try #require(control("words.result", in: view))
    let role = result.accessibilityRole?()
    #expect(role == .staticText)
    let reading: String? = result.accessibilityValue?()
    #expect(reading == "Spelling preview. Проверь Kubernetes перед релизом.")
    #expect(try store.load().vocabulary == nil)
    try await pressWordButton("words.cancel", in: view)
    #expect(try store.load().vocabulary == nil)
    try await pressWordButton("words.example", in: view)
    try await pressWordButton("words.save", in: view)
    #expect(try store.load().vocabulary?.entries.first?.spelling == "Kubernetes")
    try capture(view, name: "Words-Saved")
    try await pressWordButton("words.edit", in: view)
    try await pressWordButton("words.cancel", in: view)
    try await pressWordButton("words.remove", in: view)
    #expect(try store.load().vocabulary == nil)
    try await pressWordButton("words.example", in: view)
    let initial = navigation.windowSession
    fixture.settings.window.performClose(nil)
    #expect(navigation.windowSession != initial)
    _ = try await showWordsWindow(fixture)
    #expect(control("words.result", in: view) == nil)
    #expect(try store.load().vocabulary == nil)
}

@MainActor @Test func practiceCanTeachOnlyExplicitWordsWithoutExportingTheSample() async throws {
    NSApplication.shared.finishLaunching()
    let request = UUID()
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("Pending"), outcome: .manual("Copy"))
    let started = output.start(request, practice: true) { .secure }
    try #require(started)
    _ = output.receive(Transcript("Проверь кубернетес перед релизом."), for: request, allowsVocabulary: true)
    output.end(request, display: .hidden)
    let fixture = try GuideFixture(checkInsertion: { false }, output: output)
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    let navigation = fixture.settings.navigation
    navigation.openGuide()
    navigation.move(to: .practice)
    let view = try await showWordsWindow(fixture)
    try await pressWordButton("setup.teachSpelling", in: view)
    #expect(navigation.editingSpelling)
    try capture(view, name: "Words-Teach")
    try await pressWordButton("words.cancel", in: view)
    #expect(!navigation.editingSpelling)
    #expect(coordinator.preferences.value.vocabulary == nil)
    try await pressWordButton("setup.teachSpelling", in: view)
    #expect(control("words.spelling", in: view) != nil)
    #expect(control("words.alias", in: view) != nil)
    let fields = wordsFields(view)
    try #require(fields.count == 2)
    for value in ["Kubernetes", "кубернетес"] {
        let field = try #require(fields.first { $0.placeholderString == value })
        try #require(fixture.settings.window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)
        editor.insertText(value, replacementRange: editor.selectedRange())
        await Task.yield()
    }
    await Task.yield()
    view.layoutSubtreeIfNeeded()
    try await pressWordButton("words.save", in: view)
    #expect(!navigation.editingSpelling)
    await Task.yield()
    try capture(view, name: "Words-Compared")
    #expect(coordinator.output.sample?.text == "Проверь Kubernetes перед релизом.")
    #expect(coordinator.output.sample?.beforeVocabulary == "Проверь кубернетес перед релизом.")
    #expect(control("setup.beforeVocabulary", in: view) != nil)
    let data = try #require(fixture.defaults.data(forKey: "dictation.preferences"))
    let stored = try #require(String(data: data, encoding: .utf8))
    #expect(!stored.contains("релизом"))
    navigation.move(to: .speech)
    #expect(coordinator.output.sample == nil)
    #expect(!coordinator.output.canTeachSpelling)
    #expect(coordinator.output.pending == "Pending")
    #expect(!coordinator.last.available)
}
