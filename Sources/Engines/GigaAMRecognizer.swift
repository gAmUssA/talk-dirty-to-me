import CTranscribe
import DictationKit
import Foundation

// LocalEngines serializes access. Each session borrows the warm model for one audio segment.
final class GigaAMRecognizer {
    private let model: OpaquePointer

    static func disableLogging() {
        transcribe_log_set(nil, nil)
    }

    init(store: ModelStore, id: ModelID) throws {
        let file = try store.verifiedGigaAMFile(id)
        try Task.checkCancellation()
        var params = transcribe_model_load_params()
        transcribe_model_load_params_init(&params)
        params.backend = TRANSCRIBE_BACKEND_METAL
        // The user can unplug a removable volume while a model is warm.
        params.no_mmap = true
        var loaded: OpaquePointer?
        let status = file.path.withCString { transcribe_model_load_file($0, &params, &loaded) }
        guard status == TRANSCRIBE_OK, let loaded else { throw GigaAMError.load }
        guard let variant = id.gigaAMVariant,
            String(validatingCString: transcribe_model_variant_string(loaded)) == variant.rawValue
        else {
            transcribe_model_free(loaded)
            throw StorageError.invalidModel
        }
        model = loaded
    }

    deinit { transcribe_model_free(model) }

    func transcribe(_ audio: AudioClip, language: SpeechLanguage) throws -> String {
        try Task.checkCancellation()
        var config = transcribe_session_params()
        transcribe_session_params_init(&config)
        config.n_threads = 1
        var opened: OpaquePointer?
        guard transcribe_session_init(model, &config, &opened) == TRANSCRIBE_OK, let session = opened else {
            throw GigaAMError.load
        }
        defer { withExtendedLifetime(self) { transcribe_session_free(session) } }
        transcribe_set_abort_callback(session, { _ in Task.isCancelled }, nil)
        var run = transcribe_run_params()
        transcribe_run_params_init(&run)
        run.timestamps = TRANSCRIBE_TIMESTAMPS_SEGMENT
        let status = (language.code ?? "").withCString { hint in
            if language != .automatic { run.language = hint }
            return audio.samples.withUnsafeBufferPointer { pcm in
                transcribe_run(session, pcm.baseAddress, Int32(pcm.count), &run)
            }
        }
        try Task.checkCancellation()
        if status == TRANSCRIBE_ERR_ABORTED { throw CancellationError() }
        guard status == TRANSCRIBE_OK, let text = transcribe_full_text(session),
            let copy = String(validatingCString: text)
        else { throw GigaAMError.decode }
        return copy
    }
}

enum GigaAMError: LocalizedError {
    case load, decode

    var errorDescription: String? {
        switch self {
        case .load: "GigaAM couldn’t load on this Mac. Check Storage or choose another speech model."
        case .decode: "GigaAM couldn’t transcribe this recording. Try a shorter phrase or another model."
        }
    }
}
