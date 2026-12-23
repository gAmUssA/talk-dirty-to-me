import AVFoundation
import Synchronization

public enum InputSignal: Equatable, Sendable {
    case active, silent, stalled, disconnected
}

final class CaptureBuffer: Sendable {
    private struct State {
        var samples: [Float] = []
        var levels: [Float]
        var lastBuffer: ContinuousClock.Instant
        var zeros = 0
        var closed = false
        var invalid = false

        func stalled(at now: ContinuousClock.Instant) -> Bool {
            lastBuffer.duration(to: now) >= .seconds(3)
        }
    }
    private let state: Mutex<State>
    private let capacity: Int
    private let inputs: Range<Int>
    private let count: Int
    let rate: Double
    let channel: Int?

    // The meter-only mode owns levels for each channel and never allocates a recording.
    init(rate: Double, count: Int = 1, channel: Int? = 1, now: ContinuousClock.Instant = .now) {
        self.rate = rate
        self.channel = channel
        self.count = count
        inputs = channel.map { ($0 - 1)..<$0 } ?? 0..<count
        capacity = channel == nil ? 0 : Int(rate) * AudioClip.maximumSeconds
        var initial = State(levels: Array(repeating: 0, count: inputs.count), lastBuffer: now)
        initial.samples.reserveCapacity(capacity)
        state = Mutex(initial)
    }

    var level: Float { state.withLock { $0.levels.first ?? 0 } }
    var full: Bool { state.withLock { capacity > 0 && $0.samples.count >= capacity } }

    var levels: [Float] {
        // Copy on the reader so the tap never has to break shared array storage.
        state.withLock { state in
            let snapshot = state.levels.map { $0 }
            if channel == nil {
                for index in state.levels.indices { state.levels[index] = 0 }
            }
            return snapshot
        }
    }

    func signal(at now: ContinuousClock.Instant = .now) -> InputSignal {
        state.withLock {
            if $0.invalid || $0.closed { return .disconnected }
            if $0.stalled(at: now) { return .stalled }
            return Double($0.zeros) >= rate * 3 ? .silent : .active
        }
    }

    func append(_ samples: UnsafeBufferPointer<Float>, at index: Int = 0, now: ContinuousClock.Instant = .now) {
        state.withLock { state in
            guard !state.closed, !state.invalid, inputs.contains(index) else { return }
            let frames = channel == nil ? samples.count : min(samples.count, capacity - state.samples.count)
            guard frames > 0 else { return }
            var power: Float = 0
            var trailingZeros = state.zeros
            for sample in samples.prefix(frames) {
                guard sample.isFinite else {
                    state.invalid = true
                    return
                }
                power += sample * sample
                trailingZeros = sample == 0 ? trailingZeros + 1 : 0
            }
            state.lastBuffer = now
            let level = min(1, (power / Float(frames)).squareRoot() * 8)
            guard channel != nil else {
                state.levels[index] = max(state.levels[index], level)
                return
            }
            state.levels[0] = level
            state.zeros = trailingZeros
            state.samples.append(contentsOf: samples.prefix(frames))
        }
    }

    private func accepts(_ format: AVAudioFormat) -> Bool {
        guard Int(format.channelCount) == count, format.sampleRate == rate, !format.isInterleaved,
            format.commonFormat == .pcmFormatFloat32
        else {
            state.withLock { $0.invalid = true }
            return false
        }
        return true
    }

    @available(macOS 27, *)
    func receive(_ buffer: AVReadOnlyAudioPCMBuffer) {
        guard accepts(buffer.format) else { return }
        for index in inputs {
            guard case .float(let samples) = buffer.channelData(index) else {
                state.withLock { $0.invalid = true }
                return
            }
            samples.withUnsafeBufferPointer { append($0, at: index) }
        }
    }

    func receive(_ buffer: AVAudioPCMBuffer) {
        guard accepts(buffer.format), let data = buffer.floatChannelData else { return }
        for index in inputs {
            append(UnsafeBufferPointer(start: data[index], count: Int(buffer.frameLength)), at: index)
        }
    }

    func finish(at now: ContinuousClock.Instant = .now) -> [Float] {
        state.withLock { state in
            state.closed = true
            state.levels.removeAll()
            let samples = state.samples
            state.samples = []
            return state.invalid || state.stalled(at: now) ? [] : samples
        }
    }
}
