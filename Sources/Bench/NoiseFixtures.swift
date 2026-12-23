import AVFoundation
import DictationKit
import Foundation

enum NoiseFixtures {
    enum Condition: String, CaseIterable {
        case filtered, hum

        func mix(_ samples: [Float], seed: UInt64) throws -> [Float] {
            guard !samples.isEmpty else { throw BenchError.corpus }
            var random = seed
            var filtered: Double = 0
            let frequency = 2 * Double.pi * 167 / Double(AudioClip.sampleRate)
            let noise = samples.indices.map { index -> Double in
                if self == .hum { return sin(Double(index) * frequency) }
                random = random &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                let white = Double(random >> 32) / 2_147_483_648 - 1
                filtered = 0.97 * filtered + 0.03 * white
                return filtered
            }
            let signalPower = samples.reduce(0.0) { $0 + Double($1) * Double($1) }
            let noisePower = noise.reduce(0.0) { $0 + $1 * $1 }
            guard signalPower > 0, signalPower.isFinite, noisePower > 0 else { throw BenchError.corpus }
            let gain = (signalPower / (10 * noisePower)).squareRoot()
            let result = zip(samples, noise).map { Float(Double($0) + $1 * gain) }
            guard result.allSatisfy({ abs($0) < 1 }) else { throw BenchError.clipping }
            return result
        }
    }

    static func make(manifest: URL, in folder: URL) throws {
        let corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: manifest))
        guard corpus.validate(), !FileManager.default.fileExists(atPath: folder.path) else {
            throw BenchError.corpus
        }
        let source = manifest.deletingLastPathComponent().resolvingSymlinksInPath()
        let temporary = folder.deletingLastPathComponent().appending(path: ".noise-\(UUID())")
        let files = FileManager.default
        try files.createDirectory(
            at: temporary, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            for condition in Condition.allCases {
                let output = temporary.appending(path: condition.rawValue)
                try files.createDirectory(at: output, withIntermediateDirectories: false)
                try render(corpus, from: source, to: output, condition: condition)
            }
            try files.moveItem(at: temporary, to: folder)
        } catch {
            try files.removeItem(at: temporary)
            throw error
        }
    }

    private static func render(_ corpus: Corpus, from source: URL, to folder: URL, condition: Condition) throws {
        var samples = [Corpus.Sample]()
        for (index, sample) in corpus.samples.enumerated() {
            try Task.checkCancellation()
            let original = try sample.audio(in: source)
            let mixed = try condition.mix(original.samples, seed: UInt64(index + 1))
            let name = String(format: "%03d.caf", index + 1)
            let buffer = try AudioIO.buffer(mixed)
            let file = try AVAudioFile(forWriting: folder.appending(path: name), settings: buffer.format.settings)
            try file.write(from: buffer)
            file.close()
            samples.append(
                .init(file: name, language: sample.language, reference: sample.reference, switched: sample.switched)
            )
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let manifest = Corpus(synthetic: corpus.synthetic, samples: samples)
        try encoder.encode(manifest).write(to: folder.appending(path: "manifest.json"), options: .atomic)
    }
}

extension Corpus.Sample {
    func audio(in folder: URL) throws -> AudioClip {
        let url = folder.appendingPathComponent(file)
        let metadata = try url.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey])
        guard metadata.isSymbolicLink == false, metadata.isRegularFile == true else { throw BenchError.corpus }
        return try AudioIO.read(url)
    }
}
