import CTinyASR
import DictationKit
import Foundation
import Testing

@Test func tinyASRNativeContract() throws {
    #expect(tinyasr_version() == 10)
    #expect(TinyASRRecognizer.normalized([]).isEmpty)
    #expect(TinyASRRecognizer.normalized([-1, 0, 0.5, 1]) == [-1, 0, 0.5, 1])
    #expect(TinyASRRecognizer.normalized([-1.5, -0.25, 1.1]) == [-1, -0.25, 1])
    for language in [SpeechLanguage.english, .russian, .ukrainian] {
        let code = try #require(language.code)
        #expect(try TinyASRRecognizer.language(status: 1, code: code) == language)
    }
    #expect(throws: DictationError.silence) { try TinyASRRecognizer.language(status: 0, code: "en") }
    for (status, code) in [(1, "ua"), (1, ""), (1, "fr"), (-1, "ru"), (2, "en")] {
        #expect(throws: TinyASRError.decode) {
            try TinyASRRecognizer.language(status: Int32(status), code: code)
        }
    }
    #expect(TinyASRError.load.localizedDescription.contains("Storage"))
    #expect(TinyASRError.decode.localizedDescription.contains("Ukrainian"))
}

@Test func tinyASRJoinsOnlyCommittedWordsAcrossNativeBatches() throws {
    var transcript = TinyASRWords()
    try transcript.append(Data(#"[{"text":"It","start":0,"end":0.2}]"#.utf8))
    try transcript.append(Data("[]".utf8))
    try transcript.append(Data(#"[{"text":"’s","join":true},{"text":"готово,","join":false}]"#.utf8))
    try transcript.append(Data(#"[{"text":"дякую!"}]"#.utf8))
    #expect(transcript.text == "It’s готово, дякую!")
    for invalid in ["[", "{}", "[{}]", #"[{"text":"first"},{"text":"next","join":"no"}]"#] {
        #expect(throws: TinyASRError.decode) { try transcript.append(Data(invalid.utf8)) }
        #expect(transcript.text == "It’s готово, дякую!")
    }
}

@Test func tinyASRDoesNotStartWithoutInstalledWeightsOrAfterCancellation() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let store = ModelStore(root: root, catalog: try ModelCatalog())
    let engines = LocalEngines(store: store)
    var settings = Preferences()
    settings.speech = .tinyASR
    #expect(throws: StorageError.missing(.tinyASR)) { try TinyASRRecognizer(store: store) }
    await #expect(throws: StorageError.missing(.tinyASR)) { try await engines.prepare(settings) }
    let hum = try AudioClip(samples: Array(repeating: 0.12, count: AudioClip.sampleRate))
    await #expect(throws: DictationError.silence) { try await engines.recognize(hum, settings: settings) }
    let cancelled = Task { [settings] in
        withUnsafeCurrentTask { $0?.cancel() }
        return try await engines.recognize(hum, settings: settings)
    }
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    await engines.unload()
    await #expect(throws: StorageError.missing(.tinyASR)) { try await engines.prepare(settings) }
    #expect(try FileManager.default.contentsOfDirectory(atPath: root.path).isEmpty)
}
