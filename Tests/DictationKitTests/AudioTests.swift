import AVFoundation
import Foundation
import Testing

@testable import DictationKit

@Test func resamplesAndReadsFile() throws {
    let samples = (0..<48_000).map { Float(sin(Double($0) * 0.06)) }
    let buffer = try AudioIO.buffer(samples, rate: 48_000)
    #expect(buffer.frameLength == 48_000)
    let clip = try AudioIO.clip(from: buffer)
    #expect(buffer.frameLength == 48_000)
    #expect(abs(clip.samples.count - 16_000) <= 1)
    #expect(clip.samples.max() ?? 0 > 0.9)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).caf")
    do {
        let file = try AVAudioFile(forWriting: url, settings: buffer.format.settings)
        try file.write(from: buffer)
        file.close()
    }
    let check = try AVAudioFile(forReading: url)
    #expect(check.length == 48_000)
    #expect(check.processingFormat.sampleRate == 48_000)
    let read = try AudioIO.read(url)
    #expect(read.samples.count == 16_000)
    #expect(read.samples == clip.samples)
    try FileManager.default.removeItem(at: url)
    #expect(throws: DictationError.invalidAudio) { try AudioIO.buffer([]) }
    #expect(throws: DictationError.invalidAudio) { try AudioIO.buffer(samples, rate: 0) }
}

@Test func signalCheckRejectsTapsAndConstantNoiseButKeepsQuietSpeech() throws {
    let frame = AudioClip.sampleRate / 100
    func samples(_ frames: Int, level: Float) -> [Float] {
        Array(repeating: level, count: frames * frame)
    }
    let background = samples(50, level: 0.00005)
    let hiss = (0..<(50 * frame)).map { $0.isMultiple(of: 2) ? Float(0.007) : -0.007 }
    for signal in [
        samples(9, level: 0.4), background + [0.9] + background,
        background + samples(7, level: 0.08), hiss, hiss + samples(10, level: 0.009),
        background + samples(20, level: 0.00009) + [0.3]
    ] {
        let clip = try AudioClip(samples: signal)
        #expect(throws: DictationError.silence) { try clip.validateForRecognition() }
    }

    let quiet = background + samples(8, level: 0.0003) + [0.0015]
    try AudioClip(samples: quiet).validateForRecognition()
    try AudioClip(samples: hiss + samples(10, level: 0.02)).validateForRecognition()
    try AudioClip(samples: samples(2, level: 0) + samples(8, level: 0.1)).validateForRecognition()
}

@Test func appleRejectsWrongEngineAndUnknownScript() async throws {
    #expect(!AppleEngines.supports("你好"))
    #expect(await AppleEngines.speechStatus(.qwen17) == .unsupported)
    await #expect(throws: DictationError.languageUnavailable) { try await AppleEngines.install(.parakeet) }
    let edit = try #require(CleanupEdit("um 你好"))
    await #expect(throws: DictationError.languageUnavailable) { try await AppleEngines.approve(edit) }
    let clip = try AudioClip(samples: [0.5])
    await #expect(throws: DictationError.languageUnavailable) {
        try await AppleEngines.transcribe(clip, engine: .whisper)
    }
}

@Test func appleRequiresReadyAssetsAndEveryScript() {
    let bilingual = TranscriptRules.languages("открой pull request")
    for state in [EngineReadiness.disabled, .download, .preparing, .unsupported] {
        #expect(!state.permits(["en"], supported: ["en", "ru"]))
    }
    #expect(EngineReadiness.ready.permits(["en"], supported: ["en"]))
    #expect(!EngineReadiness.ready.permits(bilingual, supported: ["en"]))
    #expect(EngineReadiness.ready.permits(bilingual, supported: ["en", "ru"]))
    #expect(!EngineReadiness.ready.permits([], supported: ["en", "ru"]))
    #expect(!EngineReadiness.ready.permits(["und"], supported: ["und"]))
}
