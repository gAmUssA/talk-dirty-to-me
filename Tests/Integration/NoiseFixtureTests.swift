import AVFoundation
import DictationKit
import Foundation
import Testing

@Test func benchmarkNoiseIsRepeatableAndMeasuresTenDecibelsOverTheWholeClip() throws {
    let samples = (0..<AudioClip.sampleRate).map { Float(sin(Double($0) * 0.01) / 8) }
    for condition in NoiseFixtures.Condition.allCases {
        let first = try condition.mix(samples, seed: 12)
        let second = try condition.mix(samples, seed: 12)
        #expect(first == second)
        #expect(first.count == samples.count)
        let third = try condition.mix(samples, seed: 13)
        #expect((first == third) == (condition == .hum))
        let signal = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
        let noise = zip(first, samples).reduce(0.0) { sum, pair in
            let delta = Double(pair.0 - pair.1)
            return sum + delta * delta
        }
        #expect(abs(10 * log10(signal / noise) - 10) < 0.0001)
        #expect(throws: BenchError.corpus) { try condition.mix([], seed: 1) }
        #expect(throws: BenchError.corpus) { try condition.mix([0, 0], seed: 1) }
        #expect(throws: BenchError.corpus) { try condition.mix([1, .nan], seed: 1) }
        #expect(throws: BenchError.clipping) {
            try condition.mix(Array(repeating: 1.0, count: 500), seed: 42)
        }
    }
}

@Test func noisyControlsPreserveProvenanceAndRejectOverwriteOrLinkedAudio() throws {
    let files = FileManager.default
    let root = files.temporaryDirectory.appending(path: UUID().uuidString)
    try files.createDirectory(at: root, withIntermediateDirectories: false)
    defer {
        do { try files.removeItem(at: root) } catch { Issue.record(error) }
    }
    let file = root.appending(path: "clean.caf")
    let buffer = try AudioIO.buffer(Array(repeating: 0.1, count: 16_000))
    let output = try AVAudioFile(forWriting: file, settings: buffer.format.settings)
    try output.write(from: buffer)
    output.close()
    let original = try Data(contentsOf: file)
    let manifest = root.appending(path: "manifest.json")
    let sample = Corpus.Sample(file: "clean.caf", language: .mixed, reference: "Открой Swift", switched: ["Swift"])
    try JSONEncoder().encode(Corpus(synthetic: false, samples: [sample])).write(to: manifest)
    let result = root.appending(path: "controls")
    try NoiseFixtures.make(manifest: manifest, in: result)
    for condition in NoiseFixtures.Condition.allCases {
        let folder = result.appending(path: condition.rawValue)
        let raw = try Data(contentsOf: folder.appending(path: "manifest.json"))
        let corpus = try JSONDecoder().decode(Corpus.self, from: raw)
        #expect(corpus.validate() && !corpus.synthetic)
        let copy = try #require(corpus.samples.first)
        #expect(copy.reference == sample.reference && copy.switched == sample.switched)
        #expect(try copy.audio(in: folder).samples.count == 16_000)
    }
    #expect(throws: BenchError.corpus) { try NoiseFixtures.make(manifest: manifest, in: result) }
    #expect(try Data(contentsOf: file) == original)
    let renamed = root.appending(path: "linked.caf")
    try files.moveItem(at: file, to: renamed)
    try files.createSymbolicLink(at: file, withDestinationURL: renamed)
    let rejected = root.appending(path: "rejected")
    #expect(throws: BenchError.corpus) { try NoiseFixtures.make(manifest: manifest, in: rejected) }
    #expect(!files.fileExists(atPath: rejected.path))
    #expect(try files.contentsOfDirectory(atPath: root.path).allSatisfy { !$0.hasPrefix(".noise-") })
}
