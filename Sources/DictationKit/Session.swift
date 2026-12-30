import Foundation

public enum DictationPhase: String, Equatable, Sendable {
    case idle, preparing, recording, processing
}

public struct RecordingLanguage: Equatable, Sendable {
    public let request: UUID
    public let choices: [SpeechLanguage]
    public let selected: SpeechLanguage
    public let keyboard: SpeechLanguage?
}

public struct DictationSession: Sendable {
    public private(set) var phase = DictationPhase.idle
    public private(set) var request: UUID?
    public private(set) var lastFinished: UUID?
    public private(set) var preferences = Preferences()
    public private(set) var assignedProfile: DictationProfile?
    private var profileResolved = false
    private var finishWhenReady = false
    private var keyboardLanguage: SpeechLanguage?

    public init() {}

    public var profileWarmupSettings: Preferences? {
        guard phase == .recording, profileResolved, preferences.usesAppProfiles,
            preferences.speech.model != nil
        else { return nil }
        return preferences
    }

    @discardableResult
    public mutating func begin(
        _ settings: Preferences, practice: Bool = false, keyboard: () -> SpeechLanguage? = { nil }
    ) -> UUID? {
        guard phase == .idle else { return nil }
        let identifier = UUID()
        lastFinished = nil
        request = identifier
        preferences = settings
        if settings.language == .keyboard || (!practice && settings.hasKeyboardAssignment) {
            keyboardLanguage = keyboard()
        }
        phase = .preparing
        finishWhenReady = false
        return identifier
    }

    public mutating func ready(_ id: UUID) -> Bool {
        guard id == request, phase == .preparing else { return false }
        if preferences.language == .keyboard {
            let hint = keyboardLanguage.flatMap {
                $0.code != nil && preferences.speech.languages.contains($0) ? $0 : nil
            }
            preferences.language = hint ?? .automatic
            keyboardLanguage = preferences.language
        } else {
            keyboardLanguage = nil
        }
        phase = finishWhenReady ? .processing : .recording
        return true
    }

    public var recordingLanguage: RecordingLanguage? {
        guard phase == .recording, let request, preferences.speech.languages.contains(.keyboard) else { return nil }
        return RecordingLanguage(
            request: request, choices: preferences.speech.languages.filter { $0 != .keyboard },
            selected: preferences.language, keyboard: keyboardLanguage)
    }

    @discardableResult
    public mutating func chooseLanguage(_ language: SpeechLanguage, request id: UUID) -> Bool {
        guard let current = recordingLanguage, current.request == id, current.choices.contains(language)
        else { return false }
        preferences.language = language
        return true
    }

    @discardableResult
    public mutating func resolveProfile(for bundleID: String?, request id: UUID) -> Bool {
        guard request == id, phase == .preparing, !profileResolved else { return false }
        profileResolved = true
        assignedProfile = preferences.profile(for: bundleID)
        if let assignedProfile { preferences = assignedProfile.applying(to: preferences) }
        return true
    }

    public mutating func stop() -> Bool {
        if phase == .preparing { finishWhenReady = true }
        guard phase == .recording else { return false }
        phase = .processing
        return true
    }

    public mutating func end(_ id: UUID) -> Bool {
        guard id == request else { return false }
        cancel()
        lastFinished = id
        return true
    }

    public mutating func cancel() {
        request = nil
        lastFinished = nil
        preferences = Preferences()
        assignedProfile = nil
        keyboardLanguage = nil
        profileResolved = false
        phase = .idle
        finishWhenReady = false
    }
}

public struct AudioClip: Sendable {
    public static let sampleRate = 16_000
    public static let maximumSeconds = 60
    public let samples: [Float]

    static func isAudible(_ sample: Float) -> Bool { abs(sample) > 0.001 }

    public init(samples: [Float]) throws {
        guard samples.count <= Self.sampleRate * Self.maximumSeconds else { throw DictationError.tooLong }
        guard !samples.isEmpty, samples.allSatisfy(\.isFinite) else { throw DictationError.invalidAudio }
        guard samples.contains(where: Self.isAudible) else { throw DictationError.silence }
        self.samples = samples
    }
    public var duration: Double { Double(samples.count) / Double(Self.sampleRate) }
}

public enum DictationError: LocalizedError, Equatable {
    case invalidAudio, tooLong, silence, unavailable, missingSpeech, languageUnavailable, busy, noMic
    case channelUnavailable
    public var errorDescription: String? {
        switch self {
        case .invalidAudio: "No usable audio. Check the microphone and try again."
        case .tooLong: "Record up to one minute per dictation."
        case .silence: "No speech detected. Check the microphone and try again."
        case .unavailable: "This engine is unavailable on this Mac. Choose another model."
        case .missingSpeech: "Install the language in Storage before dictating."
        case .languageUnavailable: "This language is unavailable on this Mac. Choose a multilingual model."
        case .busy: "The model is still finishing a previous request. Try again."
        case .noMic: "The selected microphone is unavailable. Choose another input."
        case .channelUnavailable: "The saved channel is unavailable. Choose Check Input in Dictation settings."
        }
    }
}
