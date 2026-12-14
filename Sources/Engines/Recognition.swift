import DictationKit

extension LocalEngines {
    nonisolated func recognize(_ audio: AudioClip, settings: Preferences) async throws -> Transcript {
        let raw = try await transcribe(audio, request: SpeechRequest(settings))
        try Task.checkCancellation()
        let result = try await TranscriptProcessor(provider: self).process(raw, settings: settings)
        try Task.checkCancellation()
        return result
    }
}
