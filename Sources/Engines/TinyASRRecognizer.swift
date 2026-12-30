import CTinyASR
import DictationKit
import Foundation

// LocalEngines serializes model use. Each file borrows the speech model until the last batch is drained.
final class TinyASRRecognizer {
    private static let codes = SpeechEngine.tinyASR.languages.compactMap(\.code)
    private static let candidates = codes.joined(separator: ",")
    private static let threads: UInt32 = 4
    private let model: OpaquePointer
    private var detector: Detector

    private enum Detector {
        case cold(weights: Data, voice: Data)
        case ready(OpaquePointer)
    }

    init(store: ModelStore) throws {
        guard tinyasr_version() == 10 else { throw TinyASRError.load }
        let pack = try store.verifiedTinyASRPack()
        let loaded = pack.speech.withUnsafeBytes { speech in
            pack.voice.withUnsafeBytes { voice in
                tinyasr_load(
                    speech.bindMemory(to: UInt8.self).baseAddress, speech.count,
                    voice.bindMemory(to: UInt8.self).baseAddress, voice.count, nil, 0)
            }
        }
        guard let loaded else { throw TinyASRError.load }
        let count = tinyasr_lang_count(loaded)
        let codes = (0..<count).compactMap { index in
            tinyasr_lang(loaded, index).flatMap { String(validatingCString: $0) }
        }
        guard count == Self.codes.count, codes == Self.codes else {
            tinyasr_free(loaded)
            throw StorageError.invalidModel
        }
        tinyasr_set_threads(loaded, Self.threads)
        model = loaded
        detector = .cold(weights: pack.language, voice: pack.voice)
    }

    deinit {
        if case .ready(let handle) = detector { tinylid_free(handle) }
        tinyasr_free(model)
    }

    private func loadDetector() throws -> OpaquePointer {
        switch detector {
        case .ready(let handle): return handle
        case .cold(let weights, let voice):
            let loaded = weights.withUnsafeBytes {
                tinylid_load($0.bindMemory(to: UInt8.self).baseAddress, $0.count)
            }
            guard let loaded else { throw TinyASRError.load }
            let status = voice.withUnsafeBytes {
                tinylid_set_vad(loaded, $0.bindMemory(to: UInt8.self).baseAddress, $0.count)
            }
            guard status == 0 else {
                tinylid_free(loaded)
                throw TinyASRError.load
            }
            tinylid_set_threads(loaded, Self.threads)
            detector = .ready(loaded)
            return loaded
        }
    }

    private func detect(_ samples: [Float]) throws -> SpeechLanguage {
        let handle = try loadDetector()
        try Task.checkCancellation()
        let capacity = 32
        var result = [CChar](repeating: 0, count: capacity)
        let status = tinylid_detect(handle, samples, samples.count, Self.candidates, &result, capacity, nil)
        try Task.checkCancellation()
        guard let end = result.firstIndex(of: 0),
            let code = String(bytes: result[..<end].map { UInt8(bitPattern: $0) }, encoding: .utf8)
        else { throw TinyASRError.decode }
        return try Self.language(status: status, code: code)
    }

    static func language(status: Int32, code: String) throws -> SpeechLanguage {
        if status == 0 { throw DictationError.silence }
        guard status == 1, let language = SpeechEngine.tinyASR.languages.first(where: { $0.code == code })
        else { throw TinyASRError.decode }
        return language
    }

    func transcribe(
        _ audio: AudioClip, language: SpeechLanguage
    ) throws -> (text: String, language: SpeechLanguage) {
        try Task.checkCancellation()
        let samples = Self.normalized(audio.samples)
        let selected = language == .automatic ? try detect(samples) : language
        guard let code = selected.code else { throw DictationError.languageUnavailable }
        guard let file = tinyasr_file_new(model, code, 4, nil, 0) else { throw TinyASRError.decode }
        defer { withExtendedLifetime(self) { tinyasr_file_free(file) } }
        var transcript = TinyASRWords()
        try samples.withUnsafeBufferPointer { input in
            guard let base = input.baseAddress else { throw DictationError.invalidAudio }
            for offset in stride(from: 0, to: input.count, by: AudioClip.sampleRate) {
                try Task.checkCancellation()
                tinyasr_file_push(file, base.advanced(by: offset), min(AudioClip.sampleRate, input.count - offset))
                try transcript.drain(file)
            }
        }
        try Task.checkCancellation()
        tinyasr_file_finish(file)
        try transcript.drain(file)
        try Task.checkCancellation()
        return (transcript.text, selected)
    }

    static func normalized(_ samples: [Float]) -> [Float] {
        guard samples.contains(where: { abs($0) > 1 }) else { return samples }
        return samples.map { min(1, max(-1, $0)) }
    }
}

struct TinyASRWords {
    private struct Word: Decodable {
        let text: String
        let join: Bool?
    }

    private(set) var text = ""

    fileprivate mutating func drain(_ file: OpaquePointer) throws {
        while let batch = tinyasr_file_next(file) {
            try Task.checkCancellation()
            // The next native call invalidates the returned JSON pointer.
            try append(Data(bytes: batch, count: strlen(batch)))
        }
    }

    mutating func append(_ batch: Data) throws {
        do {
            for word in try JSONDecoder().decode([Word].self, from: batch) {
                if !text.isEmpty, word.join != true { text += " " }
                text += word.text
            }
        } catch is DecodingError {
            throw TinyASRError.decode
        }
    }
}

enum TinyASRError: LocalizedError {
    case load, decode

    var errorDescription: String? {
        switch self {
        case .load: "TinyASR couldn’t load. Check the model in Storage or choose another speech model."
        case .decode:
            "TinyASR couldn’t transcribe this recording. Choose English, Russian or Ukrainian and try again."
        }
    }
}
