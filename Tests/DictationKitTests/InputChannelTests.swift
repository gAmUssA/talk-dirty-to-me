import AVFoundation
import Foundation
import Testing

@testable import DictationKit

private func stereo(_ left: [Float], _ right: [Float]) throws -> AVAudioPCMBuffer {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2))
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(left.count + 8)))
    let tracks = try #require(buffer.floatChannelData)
    #expect(left.count == right.count)
    buffer.frameLength = AVAudioFrameCount(left.count)
    for index in left.indices {
        tracks[0][index] = left[index]
        tracks[1][index] = right[index]
    }
    return buffer
}

@Test func aChannelIsFixedForTheRecordingOnBothTapAPIs() throws {
    let left: [Float] = [1, -1, 1, -1]
    let right: [Float] = [0.002, 0, -0.002, 0]
    let first = try stereo(left, right)
    let second = try stereo([0, 0, 0, 0], right)
    let selected = CaptureBuffer(rate: 48_000, count: 2, channel: 2)
    selected.receive(first)
    #expect(selected.level > 0 && selected.level < 1)
    selected.receive(second)
    #expect(selected.finish() == right + right)
    let original = CaptureBuffer(rate: 48_000, count: 2)
    original.receive(first)
    #expect(original.finish() == left)
    if #available(macOS 27, *) {
        let current = CaptureBuffer(rate: 48_000, count: 2, channel: 2)
        current.receive(AVReadOnlyAudioPCMBuffer(copying: first))
        current.receive(AVReadOnlyAudioPCMBuffer(copying: second))
        #expect(current.finish() == right + right)
    }
}

@Test func microphoneCheckKeepsChannelPeaksWithoutRecording() throws {
    let probe = CaptureBuffer(rate: 48_000, count: 2, channel: nil)
    let impulse = try stereo([0, 0], [-1, 1])
    probe.receive(impulse)
    probe.receive(try stereo([0.0625, 0.0625], [0, 0]))
    #expect(probe.levels == [0.5, 1])
    #expect(probe.levels == [0, 0])
    if #available(macOS 27, *) {
        probe.receive(AVReadOnlyAudioPCMBuffer(copying: impulse))
        #expect(probe.levels == [0, 1])
    }
    #expect(!probe.full)
    #expect(probe.finish().isEmpty)
    probe.receive(impulse)
    #expect(probe.levels.isEmpty)
    #expect(probe.signal() == .disconnected)
}

@Test func digitalZeroNeedsThreeContinuousSecondsAndRecoversFromOneQuietSample() {
    let start = ContinuousClock.now
    let buffer = CaptureBuffer(rate: 10, now: start)
    func send(_ values: [Float], _ time: Int) -> InputSignal {
        let now = start.advanced(by: .milliseconds(time))
        values.withUnsafeBufferPointer { buffer.append($0, now: now) }
        return buffer.signal(at: now)
    }
    #expect(buffer.signal(at: start.advanced(by: .milliseconds(2999))) == .active)
    #expect(buffer.signal(at: start.advanced(by: .seconds(3))) == .stalled)
    #expect(send(Array(repeating: 0, count: 29), 3100) == .active)
    #expect(send([0], 3200) == .silent)
    #expect(send([Float.leastNormalMagnitude, 0], 3400) == .active)
    #expect(send(Array(repeating: 0, count: 28), 6200) == .active)
    #expect(send([-0.0], 6300) == .silent)
    #expect(send([], 8300) == .silent)
    #expect(buffer.signal(at: start.advanced(by: .milliseconds(9300))) == .stalled)
}

@Test func aStalledTapCannotReturnAudioWhenStopBeatsTheNextMeterUpdate() {
    let lastFrame = ContinuousClock.now
    let stop = lastFrame.advanced(by: .seconds(3))
    let buffer = CaptureBuffer(rate: 10, now: lastFrame)
    [Float(0.25)].withUnsafeBufferPointer { buffer.append($0, now: lastFrame) }
    #expect(buffer.signal(at: stop) == .stalled)
    #expect(buffer.finish(at: stop).isEmpty)

    let silent = CaptureBuffer(rate: 10, now: lastFrame)
    [Float](repeating: 0, count: 30).withUnsafeBufferPointer { silent.append($0, now: stop) }
    #expect(silent.signal(at: stop) == .silent)
    #expect(silent.finish(at: stop).count == 30)
}

@Test func changedLayoutsAndInvalidSamplesNeverReturnPartialAudio() throws {
    let stereoInput = try stereo([1], [0.5])
    let changed = CaptureBuffer(rate: 48_000, count: 2)
    changed.receive(stereoInput)
    changed.receive(try AudioIO.buffer([0.5], rate: 48_000))
    #expect(changed.signal() == .disconnected)
    #expect(changed.finish().isEmpty)
    let bad = CaptureBuffer(rate: 48_000, count: 2)
    bad.receive(stereoInput)
    bad.receive(try stereo([.nan], [1]))
    #expect(bad.signal() == .disconnected)
    #expect(bad.finish().isEmpty)
    let changedRate = CaptureBuffer(rate: 44_100, count: 2)
    changedRate.receive(stereoInput)
    #expect(changedRate.signal() == .disconnected)
    #expect(changedRate.finish().isEmpty)
}

@Test func inputSettingsArePerDeviceAndRemoveTheNewRevisionWhenTheLastChoiceIsReset() throws {
    let suite = "channels-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = PreferenceStore(defaults, previewDomain: nil)
    var prefs = Preferences()
    prefs.speech = .gigaam
    try store.save(prefs)
    let previous = try #require(defaults.data(forKey: PreferenceStore.key))
    #expect(try store.load().channel(for: "mic") == 1)
    try prefs.chooseChannel(2, for: "mic")
    try prefs.chooseChannel(4, for: "interface")
    try store.save(prefs)
    let saved = try store.load()
    #expect(saved.channel(for: "mic") == 2)
    #expect(saved.channel(for: "interface") == 4)
    #expect(saved.channel(for: "unrelated") == 1)
    let updated = try #require(defaults.data(forKey: PreferenceStore.key))
    var object = try #require(JSONSerialization.jsonObject(with: updated) as? [String: Any])
    #expect(object["schema_version"] as? Int == 9)
    object["schema_version"] = 8
    defaults.set(try JSONSerialization.data(withJSONObject: object), forKey: PreferenceStore.key)
    #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
    object["schema_version"] = 9
    var options = try #require(object["preferences"] as? [String: Any])
    for invalid in [[:], ["": 2], ["mic": 1], ["mic": 0], ["mic": Int.max]] {
        options["microphoneChannels"] = invalid
        object["preferences"] = options
        let malformed = try JSONSerialization.data(withJSONObject: object)
        defaults.set(malformed, forKey: PreferenceStore.key)
        #expect(throws: PreferenceStore.ReadError.incompatible) { try store.load() }
        #expect(defaults.data(forKey: PreferenceStore.key) == malformed)
    }
    #expect(throws: DictationError.channelUnavailable) { try prefs.chooseChannel(0, for: "mic") }
    #expect(throws: DictationError.channelUnavailable) { try prefs.chooseChannel(2, for: "") }
    try prefs.chooseChannel(1, for: "mic")
    #expect(prefs.channel(for: "interface") == 4)
    try prefs.chooseChannel(1, for: "interface")
    try store.save(prefs)
    let reset = try #require(defaults.data(forKey: PreferenceStore.key))
    let original = try #require(JSONSerialization.jsonObject(with: previous) as? NSDictionary)
    let restored = try #require(JSONSerialization.jsonObject(with: reset) as? NSDictionary)
    #expect(original == restored)
}
