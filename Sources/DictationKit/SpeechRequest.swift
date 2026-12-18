import Foundation

public enum SpeechLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case automatic, english, russian

    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .automatic: "English + Russian · Automatic"
        case .english: "English"
        case .russian: "Russian"
        }
    }

    public var code: String? {
        switch self {
        case .automatic: nil
        case .english: "en"
        case .russian: "ru"
        }
    }
}

extension SpeechEngine {
    public var languages: [SpeechLanguage] {
        switch self {
        case .gigaam, .qwen17, .qwen06, .whisper: SpeechLanguage.allCases
        case .gigaamDev, .gigaamDev10K, .parakeet: [.automatic]
        case .appleEnglish: [.english]
        case .appleRussian: [.russian]
        }
    }

    public var supportsPauseDetection: Bool {
        model?.gigaAMVariant == nil && languages.contains(.automatic)
    }
}

public struct SpeechRequest: Sendable, Equatable {
    public let engine: SpeechEngine
    public let language: SpeechLanguage
    public let decoding: SpeechDecoding

    public init(_ settings: Preferences) {
        engine = settings.speech
        language = settings.language
        let split = engine.supportsPauseDetection && settings.splitAtPauses && language == .automatic
        decoding = split ? .phrases : .continuous
    }

    public func decoderHint(segmentCount: Int) -> String? {
        // The pinned Qwen decoder accepts a prompt prefix for an uninterrupted bilingual utterance.
        if engine == .qwen17, decoding == .phrases, language == .automatic, segmentCount == 1 {
            return "Mixed"
        }
        return language.code
    }
}

public protocol SpeechRecognitionProvider: Sendable {
    func supportedLanguages(for engine: SpeechEngine) -> [SpeechLanguage]
    func transcribe(_ audio: AudioClip, request: SpeechRequest) async throws -> String
}

extension SpeechRecognitionProvider {
    public func supportedLanguages(for engine: SpeechEngine) -> [SpeechLanguage] { engine.languages }

    public func transcribe(_ audio: AudioClip, using engine: SpeechEngine) async throws -> String {
        var settings = Preferences()
        settings.speech = engine
        return try await transcribe(audio, request: SpeechRequest(settings))
    }
}
