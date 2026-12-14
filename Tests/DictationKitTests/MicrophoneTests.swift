import AVFoundation
import Foundation
import Testing

@testable import DictationKit

@Test func recordingIsBoundedAndCannotResumeAfterStop() {
    let capture = CaptureBuffer(rate: 1)
    [Float](repeating: 0.125, count: 30).withUnsafeBufferPointer { capture.append($0) }
    #expect(capture.level == 1)
    #expect(!capture.full)
    [Float](repeating: 0.1, count: 45).withUnsafeBufferPointer { capture.append($0) }
    #expect(capture.full)
    let frames = capture.finish()
    #expect(frames.count == 60)
    #expect(frames.first == 0.125)
    #expect(frames.last == 0.1)
    #expect(capture.level == 0)
    [Float](repeating: 0.9, count: 5).withUnsafeBufferPointer { capture.append($0) }
    #expect(capture.finish().isEmpty)
}

@Test @MainActor func unusedMicrophoneIsIdle() {
    let microphone = Microphone()
    #expect(!microphone.isRunning)
    #expect(microphone.level == 0)
    #expect(microphone.stop() == nil)
    #expect(throws: DictationError.noMic) { try InputDevice.audioID(for: "no-such-microphone") }
}

@Test func recordingConvertsOffTheMainActor() async throws {
    let capture = Recording(samples: Array(repeating: 0.2, count: 8_000), rate: 16_000)
    let audio = try await capture.clip()
    #expect(audio.duration == 0.5)
}

@Test func microphoneRequiresAnExplicitGrant() {
    #expect(Microphone.access(for: .denied) == .blocked)
    #expect(Microphone.access(for: .restricted) == .blocked)
    #expect(Microphone.access(for: .notDetermined) == .request)
    #expect(Microphone.access(for: .authorized) == .ready)
}
