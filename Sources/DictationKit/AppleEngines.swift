import AVFoundation
import Foundation
import FoundationModels
import Speech

public enum EngineReadiness: String, Sendable {
    case ready = "Ready"
    case download = "Download required"
    case unsupported = "Unavailable"
    case disabled = "Apple Intelligence is off"
    case preparing = "Preparing system model"

    func permits(_ languages: Set<String>, supported: Set<String>) -> Bool {
        self == .ready && !languages.isEmpty && !languages.contains("und") && languages.isSubset(of: supported)
    }
}

public enum AppleEngines {
    public static var intelligence: EngineReadiness {
        guard #available(macOS 26, *) else { return .unsupported }
        switch SystemLanguageModel.default.availability {
        case .available: return .ready
        case .unavailable(.appleIntelligenceNotEnabled): return .disabled
        case .unavailable(.modelNotReady): return .preparing
        default: return .unsupported
        }
    }

    public static func supports(_ text: String) -> Bool {
        guard #available(macOS 26, *) else { return false }
        let readiness = intelligence
        let languages = TranscriptRules.languages(text)
        let supported = languages.filter {
            $0 != "und" && SystemLanguageModel.default.supportsLocale(Locale(identifier: $0))
        }
        return readiness.permits(languages, supported: supported)
    }

    public static func speechStatus(_ engine: SpeechEngine) async -> EngineReadiness {
        guard #available(macOS 26, *), SpeechTranscriber.isAvailable, let requested = engine.locale,
            let locale = await SpeechTranscriber.supportedLocale(equivalentTo: requested)
        else { return .unsupported }
        let module = SpeechTranscriber(locale: locale, preset: .transcription)
        switch await AssetInventory.status(forModules: [module]) {
        case .installed: return .ready
        case .downloading: return .preparing
        case .supported: return .download
        default: return .unsupported
        }
    }

    public static func install(_ engine: SpeechEngine) async throws {
        guard #available(macOS 26, *), SpeechTranscriber.isAvailable, let requested = engine.locale,
            let locale = await SpeechTranscriber.supportedLocale(equivalentTo: requested)
        else { throw DictationError.languageUnavailable }
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            try await request.downloadAndInstall()
        }
        guard await speechStatus(engine) == .ready else { throw DictationError.missingSpeech }
    }

    public static func transcribe(_ clip: AudioClip, engine: SpeechEngine) async throws -> String {
        guard #available(macOS 26, *), let requested = engine.locale,
            let locale = await SpeechTranscriber.supportedLocale(equivalentTo: requested)
        else { throw DictationError.languageUnavailable }
        guard await speechStatus(engine) == .ready else { throw DictationError.missingSpeech }
        let transcriber = SpeechTranscriber(locale: locale, preset: .transcription)
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
        else { throw DictationError.missingSpeech }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let pcm = try AudioIO.convert(AudioIO.buffer(clip.samples), to: format)
        let sequence = AsyncStream<AnalyzerInput>.makeStream()
        sequence.continuation.yield(AnalyzerInput(buffer: pcm))
        sequence.continuation.finish()
        let reader = Task {
            var result = ""
            for try await part in transcriber.results where part.isFinal {
                result += String(part.text.characters)
            }
            return result.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        do {
            try Task.checkCancellation()
            try await analyzer.prepareToAnalyze(in: format)
            guard let last = try await analyzer.analyzeSequence(sequence.stream) else {
                throw DictationError.silence
            }
            try await analyzer.finalizeAndFinish(through: last)
            let text = try await reader.value
            try Task.checkCancellation()
            return text
        } catch {
            reader.cancel()
            await analyzer.cancelAndFinishNow()
            throw error
        }
    }

    @available(macOS 26, *)
    @Generable
    struct Approval {
        @Guide(description: "True only if the proposed edit preserves meaning and removes speech disfluencies.")
        var approved: Bool
    }

    public static func approve(_ edit: CleanupEdit) async throws -> Bool {
        guard #available(macOS 26, *), supports(edit.original) else { throw DictationError.languageUnavailable }
        let session = LanguageModelSession(
            model: SystemLanguageModel.default, instructions: CleanupEdit.instructions)
        let options = GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 64)
        let response = try await session.respond(to: edit.input(), generating: Approval.self, options: options)
        return response.content.approved
    }
}
