import DictationKit
import Foundation
import Testing

@Test func gigaAMBenchmarkMatchesTheLanguageHintsInSettings() throws {
    let standard = try Options(arguments: ["evaluate", "gigaam", "manifest.json"])
    #expect(standard.settings.speech == .gigaam)
    #expect(standard.settings.language == .automatic)
    #expect(standard.decoding == .continuous)
    for language in [SpeechLanguage.english, .russian] {
        let code = try #require(language.code)
        let options = try Options(arguments: ["probe", "gigaam", "manifest.json", code])
        #expect(options.settings.language == language)
        #expect(options.decoding == .continuous)
        #expect(options.hint == nil)
        #expect(SpeechRequest(options.settings).decoderHint(segmentCount: 1) == code)
    }
    let combined = try Options(arguments: ["pipeline", "gigaam", "automatic", "manifest.json"])
    #expect(combined.settings.speech == .gigaam && combined.decoding == .continuous)
    for invalid in [
        ["probe", "gigaam", "manifest.json", "Mixed"], ["probe", "gigaam", "manifest.json", ""],
        ["probe", "gigaam", "manifest.json", "uk"],
        ["context", "gigaam", "manifest.json"], ["phrases", "gigaam", "manifest.json"]
    ] {
        #expect(throws: BenchError.usage) { try Options(arguments: invalid) }
    }
}

@Test func whisperBenchmarkAcceptsOnlyExplicitSupportedHints() throws {
    for code in ["en", "ru", "uk"] {
        let options = try Options(arguments: ["probe", "whisper", "test.json", code])
        #expect(options.settings.speech == .whisper)
        #expect(options.hint == nil)
        #expect(options.settings.language.code == code)
        #expect(SpeechRequest(options.settings).decoderHint(segmentCount: 1) == code)
        #expect(options.decoding == .continuous)
    }
    for code in ["ua", "keyboard", "auto", "", "de"] {
        #expect(throws: BenchError.usage) {
            try Options(arguments: ["probe", "whisper", "test.json", code])
        }
    }
    #expect(throws: BenchError.usage) {
        try Options(arguments: ["context", "whisper", "test.json"])
    }
}

@Test(arguments: [SpeechEngine.gigaamDev, .gigaamDev10K])
func gigaAMDevBenchmarksUseTheSelectedWeightsWithoutHints(engine: SpeechEngine) throws {
    let id = engine.rawValue
    for args in [["evaluate", id, "manifest.json"], ["pipeline", id, "none", "manifest.json"]] {
        let options = try Options(arguments: args)
        #expect(options.name == id)
        #expect(options.settings.speech == engine)
        #expect(options.settings.language == .automatic)
        #expect(options.hint == nil)
        #expect(options.decoding == .continuous)
    }
    for invalid in [
        ["probe", id, "manifest.json", "ru"], ["probe", id, "manifest.json", "en"],
        ["context", id, "manifest.json"], ["phrases", id, "manifest.json"]
    ] {
        #expect(throws: BenchError.usage) { try Options(arguments: invalid) }
    }
}

@Test func benchmarkModesMatchTheAppAndKeepIndependentProbesSeparate() throws {
    #expect(Fixtures.disfluent("test it", language: .english, alternate: true) == "test test it")
    #expect(Fixtures.disfluent("test it", language: .english, alternate: false) == "um test it")
    #expect(Fixtures.disfluent("давай", language: .russian, alternate: false) == "ну давай")
    let arguments = ["pipeline", "qwen17", "automatic", "manifest.json"]
    let combined = try Options(arguments: arguments)
    #expect(combined.settings.style == .clean)
    #expect(combined.settings.speech == .qwen17)
    #expect(combined.settings.text == .automatic)
    #expect(combined.settings.fallbackToQwen)
    #expect(combined.decoding == .phrases)
    #expect(combined.usesSpeech && combined.usesText)
    let isolated = try Options(arguments: ["cleanup", "apple", "manifest.json"])
    #expect(!isolated.usesSpeech)
    #expect(!isolated.settings.fallbackToQwen)
    let alternate = try Options(arguments: ["probe", "qwen06", "manifest.json", "Russian"])
    #expect(alternate.hint == "Russian")
    #expect(alternate.decoding == .continuous)
    for invalid in [
        [], ["unknown", "qwen17", "file"], ["evaluate", "qwen", "file"],
        ["cleanup", "none", "file"], ["pipeline", "qwen17", "missing", "file"],
        ["probe", "whisper", "file", "Russian"], ["probe", "qwen17", "file", ""],
        ["context", "parakeet", "file"], ["phrases", "qwen17"]
    ] {
        #expect(throws: BenchError.usage) { try Options(arguments: invalid) }
    }
}

@Test func benchmarkRejectsInvalidFixturesAndUnavailableModels() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    #expect(throws: BenchError.usage) { try Fixtures.make(in: root, gapMS: -1) }
    #expect(throws: BenchError.usage) { try Fixtures.make(in: root, gapMS: 501) }
    #expect(throws: BenchError.corpus) { try Fixtures.make(in: root, gapMS: 0) }
    let manifest = root.appending(path: "manifest.json")
    let store = try ModelStore(root: root, catalog: ModelCatalog())
    let options = try Options(arguments: ["phrases", "parakeet", manifest.path])
    let measure = Measure(options: options, store: store)
    try JSONEncoder().encode(Corpus(synthetic: true, samples: [])).write(to: manifest)
    await #expect(throws: BenchError.corpus) { try await measure.run() }
    let sample = Corpus.Sample(file: "clip.caf", language: .english, reference: "hello", switched: [])
    try JSONEncoder().encode(Corpus(synthetic: true, samples: [sample])).write(to: manifest)
    await #expect(throws: StorageError.missing(.parakeet)) { try await measure.run() }
    let text = try Options(arguments: ["cleanup", "qwen", manifest.path])
    await #expect(throws: StorageError.missing(.cleanup)) { try await text.validate(store: store) }
}

@Test func tinyASRBenchmarkSupportsOneExplicitOrDetectedLanguagePerRecording() throws {
    for args in [
        ["evaluate", "tinyasr", "clips.json"], ["delivery", "tinyasr", "clips.json"],
        ["pipeline", "tinyasr", "none", "clips.json"]
    ] {
        let options = try Options(arguments: args)
        #expect(options.settings.speech == .tinyASR)
        #expect(options.settings.language == .automatic)
        #expect(options.decoding == .continuous)
        #expect(options.hint == nil)
    }
    for code in ["en", "ru", "uk"] {
        let options = try Options(arguments: ["probe", "tinyasr", "clips.json", code])
        #expect(options.settings.language.code == code)
        #expect(options.decoding == .continuous)
        #expect(options.hint == nil)
    }
    for code in ["ua", "keyboard", "auto", "", "de", "en,ru"] {
        #expect(throws: BenchError.usage) { try Options(arguments: ["probe", "tinyasr", "clips.json", code]) }
    }
    for operation in ["context", "phrases"] {
        #expect(throws: BenchError.usage) { try Options(arguments: [operation, "tinyasr", "clips.json"]) }
    }
}
