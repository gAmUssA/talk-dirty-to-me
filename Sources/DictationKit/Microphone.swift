import AVFoundation
import CoreAudio
import Foundation
import Synchronization

public struct InputDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String

    public static func devices() -> [InputDevice] {
        AVCaptureDevice.DiscoverySession(
            deviceTypes: [.microphone, .external], mediaType: .audio,
            position: .unspecified
        ).devices.map {
            InputDevice(id: $0.uniqueID, name: $0.localizedName)
        }
    }

    static func audioID(for uid: String) throws -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslateUIDToDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var result = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var identifier = uid as CFString
        let status = withUnsafePointer(to: &identifier) { pointer in
            AudioObjectGetPropertyData(
                AudioObjectID(kAudioObjectSystemObject), &address,
                UInt32(MemoryLayout<CFString>.size), pointer, &size, &result)
        }
        guard status == noErr, result != kAudioObjectUnknown else { throw DictationError.noMic }
        return result
    }
}

final class CaptureBuffer: Sendable {
    private struct State {
        var samples: [Float] = []
        var peak: Float = 0
        var closed = false
    }
    private let state = Mutex(State())
    private let capacity: Int
    let rate: Double

    init(rate: Double) {
        self.rate = rate
        let limit = Int(rate) * AudioClip.maximumSeconds
        capacity = limit
        state.withLock { $0.samples.reserveCapacity(limit) }
    }

    func append(_ samples: UnsafeBufferPointer<Float>) {
        state.withLock { state in
            guard !state.closed else { return }
            let count = min(samples.count, capacity - state.samples.count)
            guard count > 0 else { return }
            var power: Float = 0
            for sample in samples.prefix(count) { power += sample * sample }
            state.peak = min(1, (power / Float(count)).squareRoot() * 8)
            state.samples.append(contentsOf: samples.prefix(count))
        }
    }

    var level: Float { state.withLock { $0.peak } }
    var full: Bool { state.withLock { $0.samples.count >= capacity } }

    func finish() -> [Float] {
        state.withLock { state in
            state.closed = true
            state.peak = 0
            let samples = state.samples
            state.samples = []
            return samples
        }
    }
}

public struct Recording: Sendable {
    let samples: [Float]
    let rate: Double

    @concurrent public func clip() async throws -> AudioClip {
        try Task.checkCancellation()
        return try AudioIO.clip(from: AudioIO.buffer(samples, rate: rate))
    }
}

@MainActor
public final class Microphone {
    private var active: (engine: AVAudioEngine, buffer: CaptureBuffer)?
    public var level: Float { active?.buffer.level ?? 0 }
    public var full: Bool { active?.buffer.full ?? false }
    public var isRunning: Bool { active?.engine.isRunning ?? false }

    public init() {}

    public static var permission: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    enum Access { case ready, request, blocked }

    nonisolated static func access(for status: AVAuthorizationStatus) -> Access {
        switch status {
        case .authorized: .ready
        case .notDetermined: .request
        case .restricted, .denied: .blocked
        @unknown default: .blocked
        }
    }

    public static func authorize() async -> Bool {
        switch access(for: permission) {
        case .ready: true
        case .request: await AVCaptureDevice.requestAccess(for: .audio)
        case .blocked: false
        }
    }

    public func start(device: String?) throws {
        guard active == nil else { throw DictationError.busy }
        guard Self.permission == .authorized else { throw DictationError.noMic }
        let engine = AVAudioEngine()
        let node = engine.inputNode
        if let device {
            try node.auAudioUnit.setDeviceID(InputDevice.audioID(for: device))
        }
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.sampleRate <= 384_000, format.channelCount > 0,
            !format.isInterleaved, format.commonFormat == .pcmFormatFloat32
        else {
            throw DictationError.noMic
        }
        let buffer = CaptureBuffer(rate: format.sampleRate)
        try Self.tap(node, format: format, into: buffer)
        do {
            engine.prepare()
            try engine.start()
            active = (engine, buffer)
        } catch {
            node.removeTap(onBus: 0)
            engine.stop()
            throw error
        }
    }

    // Create the callback outside MainActor so the audio thread never inherits UI isolation.
    private nonisolated static func tap(
        _ node: AVAudioInputNode, format: AVAudioFormat,
        into output: CaptureBuffer
    ) throws {
        if #available(macOS 27, *) {
            try node.installAudioTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                guard case .float(let samples) = buffer.channelData(0) else { return }
                samples.withUnsafeBufferPointer { output.append($0) }
            }
        } else {
            node.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
                guard let data = buffer.floatChannelData else { return }
                output.append(UnsafeBufferPointer(start: data[0], count: Int(buffer.frameLength)))
            }
        }
    }

    public func stop() -> Recording? {
        guard let active else { return nil }
        self.active = nil
        active.engine.inputNode.removeTap(onBus: 0)
        active.engine.stop()
        return Recording(samples: active.buffer.finish(), rate: active.buffer.rate)
    }
}
