import DictationKit
import Foundation
import MLX
import MLXAudioSTT
import MLXLLM
import MLXLMCommon

actor LocalEngines: SpeechRecognitionProvider, TextProcessingProvider {
    private enum Recognizer {
        case mlx(any STTGenerationModel)
        case gigaam(GigaAMRecognizer)
        case tinyASR(TinyASRRecognizer)
    }

    let store: ModelStore
    private let contextual: Bool
    private let languageHint: String?
    private var recognizer: (ModelID, Recognizer)?
    private var languageModel: ModelContainer?
    private var occupied = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(store: ModelStore, contextual: Bool = false, languageHint: String? = nil) {
        self.store = store
        self.contextual = contextual
        self.languageHint = languageHint
    }

    // Keep a single owner across suspension points. The native decoders share mutable model state.
    private func acquire() async {
        if occupied {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            occupied = true
        }
    }

    private func release() {
        if waiting.isEmpty { occupied = false } else { waiting.removeFirst().resume() }
    }

    func unload() async {
        await acquire()
        defer { release() }
        recognizer = nil
        languageModel = nil
        MLX.Memory.clearCache()
    }

    enum Preparation { case speechOnly, full }

    func prepare(_ settings: Preferences, scope: Preparation = .full) async throws -> String? {
        await acquire()
        defer { release() }
        try Task.checkCancellation()
        MLX.Memory.cacheLimit = 128 * 1024 * 1024
        if let model = settings.speech.model {
            _ = try await speech(model)
        } else {
            recognizer = nil
        }
        guard scope == .full else { return nil }
        if TranscriptRules.candidates(for: settings).contains(.qwen), store.installed(.cleanup) {
            do {
                _ = try await textModel()
            } catch {
                try Task.checkCancellation()
                return "Qwen cleanup is unavailable. " + error.localizedDescription
            }
        } else {
            languageModel = nil
        }
        return nil
    }

    func transcribe(_ audio: AudioClip, request: SpeechRequest) async throws -> String {
        try await decodeRecording(audio, request: request).text
    }

    func decodeRecording(
        _ audio: AudioClip, request: SpeechRequest
    ) async throws -> (text: String, language: SpeechLanguage) {
        let engine = request.engine
        try Task.checkCancellation()
        try audio.validateForRecognition()
        guard let model = engine.model else {
            return (try await AppleEngines.transcribe(audio, engine: engine), request.language)
        }
        await acquire()
        defer { release() }
        try Task.checkCancellation()
        let recognizer = try await speech(model)
        try Task.checkCancellation()
        switch recognizer {
        case .tinyASR(let decoder):
            return try decoder.transcribe(audio, language: request.language)
        case .gigaam(let decoder):
            return try decodeSegments(audio, request: request) { segment, _ in
                try decoder.transcribe(segment, language: request.language)
            }
        case .mlx(let instance):
            guard instance.sampleRate == AudioClip.sampleRate else { throw DictationError.invalidAudio }
            return try decodeSegments(audio, request: request) { segment, hint in
                decode(segment, with: instance, language: hint)
            }
        }
    }

    private func decodeSegments(
        _ audio: AudioClip, request: SpeechRequest, decodeSegment: (AudioClip, String?) throws -> String
    ) throws -> (text: String, language: SpeechLanguage) {
        let segments = try request.segments(for: audio)
        let hint = languageHint ?? request.decoderHint(segmentCount: segments.count)
        var parts: [String] = []
        for segment in segments {
            try Task.checkCancellation()
            let output = try decodeSegment(segment, hint)
            if !output.isEmpty { parts.append(output) }
        }
        try Task.checkCancellation()
        return (parts.joined(separator: " "), request.language)
    }

    private func decode(
        _ audio: AudioClip, with modelInstance: any STTGenerationModel, language: String?
    ) -> String {
        let params = STTGenerateParameters(
            maxTokens: min(
                modelInstance.defaultGenerationParameters.maxTokens, max(64, Int(audio.duration * 16))),
            temperature: 0, topP: 1, topK: 0, language: language, chunkDuration: 30,
            minChunkDuration: 0.1
        )
        let samples = MLXArray(audio.samples)
        if contextual, let qwen = modelInstance as? Qwen3ASRModel {
            let context = "The speaker switches between English and Russian. Русская и английская речь."
            return qwen.generate(
                audio: samples, maxTokens: params.maxTokens, context: context,
                chunkDuration: 30, minChunkDuration: 0.1
            ).text
        }
        return modelInstance.generate(audio: samples, generationParameters: params).text
    }

    func supports(_ text: String, using engine: TextEngine) -> Bool {
        switch engine {
        case .apple: AppleEngines.supports(text)
        case .qwen: store.installed(.cleanup)
        case .automatic, .none: false
        }
    }

    func approve(_ edit: CleanupEdit, using engine: TextEngine) async throws -> Bool {
        try Task.checkCancellation()
        if engine == .apple { return try await AppleEngines.approve(edit) }
        guard engine == .qwen else { throw DictationError.unavailable }
        await acquire()
        defer { release() }
        try Task.checkCancellation()
        let model = try await textModel()
        let session = ChatSession(
            model,
            instructions: CleanupEdit.instructions + "\nReply with only YES to approve or NO to decline.",
            generateParameters: GenerateParameters(maxTokens: 12, temperature: 0),
            additionalContext: ["enable_thinking": false]
        )
        let result = try await session.respond(to: edit.input())
        try Task.checkCancellation()
        return try CleanupEdit.parseApproval(result)
    }

    private func speech(_ id: ModelID) async throws -> Recognizer {
        try store.requireInstalled(id)
        if let recognizer, recognizer.0 == id { return recognizer.1 }
        recognizer = nil
        MLX.Memory.clearCache()
        let model: Recognizer
        switch id {
        case .tinyASR:
            model = .tinyASR(try TinyASRRecognizer(store: store))
        case .gigaam, .gigaamDev, .gigaamDev10K:
            model = .gigaam(try GigaAMRecognizer(store: store, id: id))
        case .qwen17, .qwen06:
            model = .mlx(try await Qwen3ASRModel.fromModelDirectory(store.verifiedDirectory(id)))
        case .parakeet:
            model = .mlx(try ParakeetModel.fromDirectory(store.verifiedDirectory(id)))
        case .whisper:
            model = .mlx(try await WhisperModel.fromDirectory(store.verifiedDirectory(id)))
        case .cleanup:
            throw DictationError.unavailable
        }
        try Task.checkCancellation()
        recognizer = (id, model)
        return model
    }

    private func textModel() async throws -> ModelContainer {
        try store.requireInstalled(.cleanup)
        if let languageModel { return languageModel }
        let folder = try store.verifiedDirectory(.cleanup)
        let model = try await LLMModelFactory.shared.loadContainer(from: folder, using: LocalTokenizerLoader())
        try Task.checkCancellation()
        languageModel = model
        return model
    }
}
