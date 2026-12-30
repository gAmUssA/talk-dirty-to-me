import DictationKit
import Foundation

enum BenchError: LocalizedError {
    case usage, corpus, clipping

    var errorDescription: String? {
        switch self {
        case .usage:
            """
            Usage: DictationBench status | feedback | install-apple ENGINE | transcribe ENGINE AUDIO
                   DictationBench evaluate|phrases|context|delivery ENGINE MANIFEST
                   DictationBench probe QWEN_ENGINE MANIFEST LANGUAGE_HINT
                   DictationBench probe gigaam MANIFEST en|ru
                   DictationBench probe whisper MANIFEST en|ru|uk
                   DictationBench probe tinyasr MANIFEST en|ru|uk
                   DictationBench cleanup apple|qwen MANIFEST
                   DictationBench pipeline SPEECH_ENGINE TEXT_ENGINE MANIFEST
                   DictationBench fixtures|disfluencies DIRECTORY [GAP_MS]
                   DictationBench noise MANIFEST NEW_DIRECTORY
            """
        case .clipping:
            "Adding noise would clip a sample. Lower the source level and generate the controls again."
        case .corpus:
            "Invalid benchmark manifest. Check the version, paths, scripts and reference text."
        }
    }
}

struct Options {
    enum Operation: String {
        case evaluate, phrases, context, probe, cleanup, pipeline, delivery
    }

    let operation: Operation
    let manifest: URL
    let settings: Preferences
    let hint: String?
    var usesSpeech: Bool { operation != .cleanup }
    var usesText: Bool { operation == .cleanup || operation == .pipeline }
    var decoding: SpeechDecoding { SpeechRequest(settings).decoding }
    var name: String { usesSpeech ? settings.speech.rawValue : settings.text.rawValue }

    init(arguments: [String]) throws {
        guard let first = arguments.first, let operation = Operation(rawValue: first),
            arguments.count == (operation == .probe || operation == .pipeline ? 4 : 3)
        else {
            throw BenchError.usage
        }
        self.operation = operation
        manifest = URL(fileURLWithPath: arguments[operation == .pipeline ? 3 : 2])
        var preferences = Preferences()
        if operation == .cleanup {
            guard let engine = TextEngine(rawValue: arguments[1]), engine == .qwen || engine == .apple
            else { throw BenchError.usage }
            preferences.style = .clean
            preferences.text = engine
            preferences.fallbackToQwen = false
        } else {
            guard let engine = SpeechEngine(rawValue: arguments[1]) else { throw BenchError.usage }
            preferences.speech = engine
        }
        hint = try Self.configureDecoder(operation, arguments: arguments, preferences: &preferences)
        if operation == .pipeline {
            guard let engine = TextEngine(rawValue: arguments[2]) else { throw BenchError.usage }
            preferences.style = .clean
            preferences.text = engine
        }
        settings = preferences
    }

    private static func configureDecoder(
        _ operation: Operation, arguments: [String], preferences: inout Preferences
    ) throws -> String? {
        preferences.splitAtPauses = operation == .phrases || operation == .pipeline || operation == .delivery
        if operation == .phrases, preferences.speech.model?.gigaAMVariant != nil || preferences.speech == .tinyASR {
            throw BenchError.usage
        }
        guard operation == .probe || operation == .context else { return nil }
        if operation == .probe, [.gigaam, .whisper, .tinyASR].contains(preferences.speech) {
            guard let language = preferences.speech.languages.first(where: { $0.code == arguments[3] })
            else { throw BenchError.usage }
            preferences.language = language
            return nil
        }
        guard preferences.speech == .qwen17 || preferences.speech == .qwen06 else { throw BenchError.usage }
        guard operation == .probe else { return nil }
        let hint = arguments[3]
        guard !hint.isEmpty, hint.count <= 80 else { throw BenchError.usage }
        return hint
    }

    func validate(store: ModelStore) async throws {
        if usesSpeech {
            if let model = settings.speech.model {
                try store.requireInstalled(model)
            } else if await AppleEngines.speechStatus(settings.speech) != .ready {
                throw DictationError.missingSpeech
            }
        } else if settings.text == .apple {
            guard AppleEngines.intelligence == .ready else { throw DictationError.unavailable }
        } else {
            try store.requireInstalled(.cleanup)
        }
    }
}
