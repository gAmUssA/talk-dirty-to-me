import AVFoundation
import CoreAudio
import Foundation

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

    static func device(_ audioID: AudioDeviceID) throws -> Self {
        func property(_ selector: AudioObjectPropertySelector) throws -> String {
            var address = AudioObjectPropertyAddress(
                mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain)
            var value: Unmanaged<CFString>?
            var size = UInt32(MemoryLayout.size(ofValue: value))
            let status = AudioObjectGetPropertyData(audioID, &address, 0, nil, &size, &value)
            guard status == noErr, let value else { throw DictationError.noMic }
            return value.takeRetainedValue() as String
        }
        let uid = try property(kAudioDevicePropertyDeviceUID)
        guard !uid.isEmpty else { throw DictationError.noMic }
        return try Self(id: uid, name: property(kAudioObjectPropertyName))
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
    private struct Active {
        let engine: AVAudioEngine
        let buffer: CaptureBuffer
        let id: AudioDeviceID
        let device: InputDevice

        var connected: Bool { engine.isRunning && engine.inputNode.auAudioUnit.deviceID == id }
    }

    private var active: Active?
    public var level: Float { active?.buffer.level ?? 0 }
    public var full: Bool { active?.buffer.full ?? false }
    public var isRunning: Bool { active?.connected == true }
    public var levels: [Float] { active?.buffer.levels ?? [] }
    public var channel: Int? { active?.buffer.channel }
    public var device: InputDevice? { active?.device }
    public var signal: InputSignal {
        guard let active, active.connected else { return .disconnected }
        return active.buffer.signal()
    }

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

    public func start(device: String?, channelFor: (String) -> Int = { _ in 1 }) throws {
        try open(device: device) { channelFor($0) }
    }

    public func check(device: String?) throws {
        try open(device: device) { _ in nil }
    }

    private func open(device: String?, selection: (String) -> Int?) throws {
        guard active == nil else { throw DictationError.busy }
        guard Self.permission == .authorized else { throw DictationError.noMic }
        let engine = AVAudioEngine()
        let node = engine.inputNode
        if let device {
            try node.auAudioUnit.setDeviceID(InputDevice.audioID(for: device))
        }
        let audioID = node.auAudioUnit.deviceID
        let source = try InputDevice.device(audioID)
        guard device == nil || source.id == device else { throw DictationError.noMic }
        let format = node.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.sampleRate <= 384_000, format.channelCount > 0,
            !format.isInterleaved, format.commonFormat == .pcmFormatFloat32
        else {
            throw DictationError.noMic
        }
        let count = Int(format.channelCount)
        let channel = selection(source.id)
        if let channel, !(1...count).contains(channel) { throw DictationError.channelUnavailable }
        let buffer = CaptureBuffer(rate: format.sampleRate, count: count, channel: channel)
        try Self.tap(node, format: format, into: buffer)
        do {
            engine.prepare()
            try engine.start()
            guard node.auAudioUnit.deviceID == audioID else { throw DictationError.noMic }
            active = Active(engine: engine, buffer: buffer, id: audioID, device: source)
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
                output.receive(buffer)
            }
        } else {
            node.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
                output.receive(buffer)
            }
        }
    }

    public func stop() -> Recording? {
        guard let active else { return nil }
        self.active = nil
        let valid = active.connected && active.buffer.channel != nil && active.buffer.signal() != .disconnected
        active.engine.inputNode.removeTap(onBus: 0)
        active.engine.stop()
        let samples = active.buffer.finish()
        guard valid else { return nil }
        return Recording(samples: samples, rate: active.buffer.rate)
    }
}
