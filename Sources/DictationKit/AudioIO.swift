import AVFoundation
import Foundation
import Synchronization

public enum AudioIO {
    public static func read(_ url: URL) throws -> AudioClip {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let format = file.processingFormat
        guard file.length > 0 else { throw DictationError.invalidAudio }
        guard Double(file.length) / format.sampleRate <= Double(AudioClip.maximumSeconds),
            file.length <= Int64(UInt32.max), format.channelCount <= 8
        else {
            throw DictationError.tooLong
        }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length))
        else { throw DictationError.invalidAudio }
        // AVAudioFile may return a short read before EOF, even for uncompressed PCM.
        guard let part = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_384),
            let destination = buffer.floatChannelData
        else { throw DictationError.invalidAudio }
        while buffer.frameLength < buffer.frameCapacity {
            let remaining = min(buffer.frameCapacity - buffer.frameLength, part.frameCapacity)
            try file.read(into: part, frameCount: remaining)
            guard part.frameLength > 0, let source = part.floatChannelData else {
                throw DictationError.invalidAudio
            }
            for channel in 0..<Int(format.channelCount) {
                destination[channel].advanced(by: Int(buffer.frameLength))
                    .update(from: source[channel], count: Int(part.frameLength))
            }
            buffer.frameLength += part.frameLength
        }
        return try clip(from: buffer)
    }

    public static func clip(from buffer: AVAudioPCMBuffer) throws -> AudioClip {
        guard
            let format = AVAudioFormat(standardFormatWithSampleRate: Double(AudioClip.sampleRate), channels: 1)
        else { throw DictationError.invalidAudio }
        let output = try convert(buffer, to: format)
        guard let data = output.floatChannelData else { throw DictationError.invalidAudio }
        return try AudioClip(
            samples: Array(UnsafeBufferPointer(start: data[0], count: Int(output.frameLength))))
    }

    public static func buffer(
        _ samples: [Float], rate: Double = Double(AudioClip.sampleRate)
    ) throws -> AVAudioPCMBuffer {
        guard !samples.isEmpty, samples.count <= Int(UInt32.max), rate.isFinite, rate > 0,
            let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1),
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
            let channels = buffer.floatChannelData
        else { throw DictationError.invalidAudio }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            if let start = source.baseAddress { channels[0].update(from: start, count: samples.count) }
        }
        return buffer
    }

    static func convert(_ input: AVAudioPCMBuffer, to target: AVAudioFormat) throws -> AVAudioPCMBuffer {
        guard input.frameLength > 0, input.format.sampleRate > 0 else { throw DictationError.invalidAudio }
        if input.format == target { return input }
        let frames = ceil(Double(input.frameLength) * target.sampleRate / input.format.sampleRate)
        guard frames.isFinite, frames > 0, frames < Double(UInt32.max) - 1024,
            let converter = AVAudioConverter(from: input.format, to: target),
            let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(frames) + 1024)
        else { throw DictationError.invalidAudio }
        let feed = OneBuffer(input)
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, state in
            let next = feed.take()
            state.pointee = next == nil ? .endOfStream : .haveData
            return next
        }
        if let error { throw error }
        guard status != .error, output.frameLength > 0 else { throw DictationError.invalidAudio }
        return output
    }
}

// AVAudioConverter pulls synchronously. The source is immutable and is returned at most once.
private final class OneBuffer: @unchecked Sendable {
    private let buffer: AVAudioPCMBuffer
    private let sent = Mutex(false)
    init(_ buffer: AVAudioPCMBuffer) { self.buffer = buffer }
    func take() -> AVAudioPCMBuffer? {
        let first = sent.withLock { sent in
            defer { sent = true }
            return !sent
        }
        return first ? buffer : nil
    }
}
