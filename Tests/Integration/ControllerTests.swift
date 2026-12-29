import AppKit
import DictationKit
import Testing

@MainActor @Test func feedbackBoundsAndClearsTheWaveform() {
    let feedback = Feedback()
    feedback.update(level: 0.9, elapsed: 10)
    #expect(feedback.timer == "0:00")
    #expect(feedback.levels.count == 26)
    feedback.present(.recording)
    feedback.update(level: .infinity, elapsed: -100)
    #expect(feedback.levels.last == 0)
    #expect(feedback.elapsed == 0)
    feedback.update(level: 0.4, elapsed: 7)
    #expect(feedback.timer == "0:07")
    #expect(feedback.levels.last == 0.4)
    feedback.update(level: 1.2, elapsed: 100)
    #expect(feedback.timer == "1:00")
    #expect(feedback.levels.last == 1)
    feedback.present(.processing)
    #expect(feedback.levels.allSatisfy { $0 == 0 })
    feedback.present(.message("Check input"))
    feedback.present(.hidden)
    #expect(feedback.display == .hidden)
}

@MainActor @Test func controllerPersistsConfigAndRequiresResetForIncompatibleSettings() throws {
    let domain = "dictation-integration-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let store = PreferenceStore(defaults)
    let controller = PreferencesController(store: store)
    controller.binding(\.style).wrappedValue = .clean
    controller.set(\.shortcut, .optionShiftD)
    #expect(try store.load().style == .clean)
    #expect(try store.load().shortcut == .optionShiftD)
    let key = try #require(defaults.persistentDomain(forName: domain)?.keys.first)
    defaults.set("invalid", forKey: key)
    let recovered = PreferencesController(store: store)
    #expect(recovered.needsReset)
    recovered.set(\.speech, .parakeet)
    #expect(defaults.string(forKey: key) == "invalid")
    recovered.reset()
    #expect(!recovered.needsReset)
    #expect(try store.load() == Preferences())
}

@MainActor @Test func missingModelCannotStartAudioOrDeliverAnything() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let location = ModelLocation(base: root)
    let library = ModelLibrary(location: location)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await library.refreshLocal()
    #expect(library.connected)
    #expect(!library.ready(.qwen17))
    #expect(library.readiness(.qwen17) == "Download required")
    let domain = "dictation-integration-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: domain))
    defer { defaults.removePersistentDomain(forName: domain) }
    let preferences = PreferencesController(store: PreferenceStore(defaults))
    let coordinator = DictationCoordinator(preferences: preferences, library: library)
    coordinator.handle(.begin)
    #expect(coordinator.phase == .idle)
    #expect(!coordinator.canCopy)
    #expect(coordinator.feedback.display != .hidden)
    coordinator.handle(.finish)
    coordinator.handle(.cancel)
    #expect(coordinator.feedback.display == .hidden)
    try FileManager.default.removeItem(at: location.load())
    await library.refreshLocal()
    #expect(library.readiness(.qwen17) == "Drive disconnected")
    try coordinator.close()
}

@Test func noiseCannotReachAnySpeechEngine() async throws {
    let missing = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let provider = LocalEngines(store: ModelStore(root: missing, catalog: try ModelCatalog()))
    let impulse = try AudioClip(
        samples: [0.9] + Array(repeating: 0, count: AudioClip.sampleRate))
    for engine in SpeechEngine.allCases {
        await #expect(throws: DictationError.silence) {
            try await provider.transcribe(impulse, using: engine)
        }
    }
}

@MainActor @Test func closingTheLibraryPreventsLateEngineLoads() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await library.refreshLocal()
    try #require(library.engines != nil)
    var settings = Preferences()
    settings.speech = .gigaam
    library.prepare(settings)
    library.close()
    await library.refreshLocal()
    library.prepare(settings)
    await library.waitForUnload()
    #expect(library.engines == nil)
    #expect(library.manager == nil)
    #expect(!library.warming)
    library.close()
    await library.waitForUnload()
}

@MainActor @Test func quittingBeforeDownloadStartsLeavesNoStagedModel() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await library.refreshLocal()
    let folder = try #require(library.manager?.store.root)
    var settings = Preferences()
    settings.speech = .gigaam
    library.install(.gigaam, preferences: settings)
    #expect(library.transferring == .gigaam)
    library.close()
    await library.waitForUnload()
    #expect(!library.modifying)
    #expect(library.engines == nil)
    #expect(library.issue == nil)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)
}

@Test(arguments: [SpeechEngine.gigaam, .gigaamDev, .gigaamDev10K])
func gigaAMFailsBeforeDecodingAnUnavailableOrDamagedModel(engine: SpeechEngine) async throws {
    let id = try #require(engine.model)
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = ModelStore(root: root, catalog: try ModelCatalog())
    let provider = LocalEngines(store: store)
    let audio = try AudioClip(
        samples: Array(repeating: Float.zero, count: 4_000) + Array(repeating: 0.1, count: 12_000))
    var settings = Preferences()
    settings.speech = engine
    await #expect(throws: StorageError.offline) { try await provider.prepare(settings) }
    await #expect(throws: StorageError.offline) { try await provider.prepare(settings, scope: .speechOnly) }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await #expect(throws: StorageError.missing(id)) {
        try await provider.transcribe(audio, using: engine)
    }
    try FileManager.default.createDirectory(at: store.directory(id), withIntermediateDirectories: false)
    await #expect(throws: StorageError.invalidModel) { try await provider.prepare(settings) }
    await #expect(throws: StorageError.invalidModel) { try await provider.prepare(settings, scope: .speechOnly) }
    await #expect(throws: StorageError.invalidModel) {
        try await provider.transcribe(audio, using: engine)
    }
    let cancelled = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await provider.transcribe(audio, using: engine)
    }
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    await provider.unload()
}

@Test func speechPreparationLeavesCleanupForTheFullLoad() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store = ModelStore(root: root, catalog: try ModelCatalog())
    let folder = store.directory(.cleanup)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    // Sparse files pass inventory but fail the first checksum before any model code can run.
    let sizes: [String: UInt64] = [
        "added_tokens.json": 707, "config.json": 937, "merges.txt": 1_671_853,
        "model.safetensors": 968_080_210, "model.safetensors.index.json": 49_731,
        "special_tokens_map.json": 613, "tokenizer.json": 11_422_654, "tokenizer_config.json": 9_706,
        "vocab.json": 2_776_833
    ]
    for (name, bytes) in sizes {
        let file = folder.appending(path: name)
        try Data().write(to: file)
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: bytes)
        try handle.close()
    }
    try #require(store.installed(.cleanup))
    var settings = Preferences()
    settings.speech = .appleEnglish
    settings.style = .clean
    settings.text = .qwen
    let provider = LocalEngines(store: store)
    #expect(try await provider.prepare(settings, scope: .speechOnly) == nil)
    let notice = try await provider.prepare(settings)
    #expect(notice?.contains("added_tokens.json") == true)
    await provider.unload()
}

@Test func realEngineFailuresAndOfflineFallback() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let engines = LocalEngines(store: ModelStore(root: root, catalog: try ModelCatalog()))
    let audio = try AudioClip(
        samples: Array(repeating: Float.zero, count: 4_000) + Array(repeating: 0.1, count: 12_000))
    await #expect(throws: StorageError.offline) {
        try await engines.recognize(audio, settings: Preferences())
    }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    await #expect(throws: StorageError.missing(.qwen17)) {
        try await engines.recognize(audio, settings: Preferences())
    }
    var preferences = Preferences()
    preferences.style = .clean
    preferences.text = .qwen
    let processor = TranscriptProcessor(provider: engines)
    let output = try await processor.process("ну git status", settings: preferences)
    #expect(output.text == "ну git status")
    #expect(output.notice != nil)
    preferences.text = .none
    #expect(try await processor.process("  unchanged ", settings: preferences) == Transcript("  unchanged "))
    preferences.style = .natural
    #expect(try await processor.process("check логи", settings: preferences).text == "Check логи.")
    preferences.style = .verbatim
    #expect(try await processor.process("ну  ну", settings: preferences).text == "ну  ну")
    await engines.unload()
}

@Test func styleExampleUsesTheBilingualWordsFromThePlan() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let provider = LocalEngines(store: ModelStore(root: root, catalog: try ModelCatalog()))
    let formatter = TranscriptProcessor(provider: provider)
    let source = "ну эээ давай давай проверим этот pull request и um merge it tomorrow"
    var settings = Preferences()
    settings.style = .verbatim
    #expect(try await formatter.process(source, settings: settings).text == source)
    settings.style = .natural
    let natural = try await formatter.process(source, settings: settings)
    #expect(natural.text == "Ну, эээ, давай, давай проверим этот pull request и, um, merge it tomorrow.")
    settings.style = .clean
    settings.text = .qwen
    let unavailable = try await formatter.process(source, settings: settings)
    #expect(unavailable.text == source)
    #expect(unavailable.outcome == .fallback)
    #expect(CleanupEdit(source)?.proposed == "Давай проверим этот pull request и merge it tomorrow.")
}
