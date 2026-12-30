import DictationKit

extension LocalEngines {
    nonisolated func recognize(_ audio: AudioClip, settings: Preferences) async throws -> Transcript {
        let recording = try await decodeRecording(audio, request: SpeechRequest(settings))
        try Task.checkCancellation()
        var processing = settings
        processing.language = recording.language
        let result = try await TranscriptProcessor(provider: self).process(recording.text, settings: processing)
        try Task.checkCancellation()
        return result
    }
}
