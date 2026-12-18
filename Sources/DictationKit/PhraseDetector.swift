import Foundation

public enum SpeechDecoding: String, CaseIterable, Sendable {
    case continuous, phrases
}

private struct PauseRule {
    let quietFrames: Int
    let quiet: Float
    let silence: Float?

    static let standard = Self(quietFrames: 30, quiet: 0.003, silence: 0.0001)
    static let sustained = Self(quietFrames: 60, quiet: 0.003, silence: 0.00003)
    static let gigaSilence = Self(quietFrames: 25, quiet: 0.0001, silence: nil)
    static let gigaQuiet = Self(quietFrames: 40, quiet: 0.001, silence: nil)
}

private struct Pause {
    let rule: PauseRule
    private var quietFrames = 0
    private var silentFrames = 0
    private var longestSilence = 0

    // Each frame spans 10 ms. A soft consonant can fall below the quiet threshold.
    var isBoundary: Bool { quietFrames >= rule.quietFrames || longestSilence >= 8 }

    mutating func append(meanSquare: Float) {
        quietFrames += 1
        guard let silence = rule.silence else { return }
        silentFrames = meanSquare <= silence * silence ? silentFrames + 1 : 0
        longestSilence = max(longestSilence, silentFrames)
    }
}

extension SpeechRequest {
    public func segments(for audio: AudioClip) throws -> [AudioClip] {
        // Beyond its training window, GigaAM can drop speech across a language switch.
        if engine.model?.gigaAMVariant != nil {
            let window: Double = 25
            guard audio.duration > window else { return [audio] }
            return try audio.phrases(rule: .gigaSilence).flatMap { part in
                part.duration > window ? try part.phrases(rule: .gigaQuiet) : [part]
            }
        }
        guard decoding == .phrases else { return [audio] }
        return try audio.phrases(rule: engine == .qwen17 ? .sustained : .standard)
    }
}

extension AudioClip {
    private static let frameSize = sampleRate / 100

    private func meanSquare(at offset: Int) -> Float {
        let block = samples[offset..<min(offset + Self.frameSize, samples.count)]
        return block.reduce(Float.zero) { $0 + $1 * $1 } / Float(block.count)
    }

    public func validateForRecognition() throws {
        let frame = Self.frameSize
        guard samples.count >= 10 * frame else { throw DictationError.silence }
        let powers = stride(from: 0, through: samples.count - frame, by: frame)
            .map(meanSquare(at:)).sorted()
        // Require 80 ms above the estimated background. A spike or steady hum can fool speech decoders.
        let background = powers[powers.count / 10]
        let threshold: Float = max(0.0001 * 0.0001, background * 1.6 * 1.6)
        guard powers[powers.count - 8] > threshold else { throw DictationError.silence }
    }

    public func phrases() throws -> [AudioClip] {
        try phrases(rule: .standard)
    }

    fileprivate func phrases(rule: PauseRule) throws -> [AudioClip] {
        let frame = Self.frameSize
        let minimum = Self.sampleRate / 2
        let threshold = rule.quiet * rule.quiet
        var previousVoice: Int?
        var firstVoice = 0
        var voiceFrames = 0
        var audible = false
        var pause = Pause(rule: rule)
        var cuts: [Int] = []
        var pendingCut: Int?
        for start in stride(from: 0, to: samples.count, by: frame) {
            let meanSquare = meanSquare(at: start)
            guard meanSquare > threshold else {
                pause.append(meanSquare: meanSquare)
                continue
            }
            if let previousVoice {
                if pause.isBoundary, audible, voiceFrames >= 30, previousVoice - firstVoice >= minimum {
                    pendingCut = (previousVoice + frame + start) / 2
                    firstVoice = start
                    voiceFrames = 0
                    audible = false
                }
            } else {
                firstVoice = start
            }
            pause = Pause(rule: rule)
            voiceFrames += 1
            if !audible {
                audible = samples[start..<min(start + frame, samples.count)].contains(where: Self.isAudible)
            }
            if let pending = pendingCut, audible, voiceFrames >= 30, start - firstVoice >= minimum {
                cuts.append(pending)
                pendingCut = nil
            }
            previousVoice = start
        }
        guard !cuts.isEmpty else { return [self] }
        var start = 0
        return try (cuts + [samples.count]).map { end in
            defer { start = end }
            return try AudioClip(samples: Array(samples[start..<end]))
        }
    }
}
