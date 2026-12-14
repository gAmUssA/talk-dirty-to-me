import DictationKit
import Foundation
import MLX

struct MeasurementSummary: Encodable {
    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case engine, operation, textEngine, synthetic, warmupMS, warm, accepted, peakMLXBytes
        case fallbackCount, processors, outcomes, groups
    }
    let schemaVersion = 2
    let engine: String
    let operation: String
    let textEngine: String?
    let synthetic: Bool
    let warmupMS: Double
    let warm: Timings
    let accepted: Timings?
    let peakMLXBytes: Int
    let fallbackCount: Int
    let processors: [String: Int]
    let outcomes: [String: Int]
    let groups: [String: Score]
}

struct Measure {

    let options: Options
    let engines: LocalEngines

    init(options: Options, store: ModelStore) {
        self.options = options
        engines = LocalEngines(
            store: store, contextual: options.operation == .context, languageHint: options.hint)
    }

    func run() async throws -> MeasurementSummary {
        let manifest = options.manifest
        let corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: manifest))
        guard corpus.validate(), let first = corpus.samples.first else { throw BenchError.corpus }
        try await options.validate(store: engines.store)
        let folder = manifest.deletingLastPathComponent().resolvingSymlinksInPath()
        let coldStart = ContinuousClock.now
        if options.usesSpeech {
            if let notice = try await engines.prepare(options.settings) {
                FileHandle.standardError.write(Data((notice + "\n").utf8))
            }
        }
        _ = try await evaluate(first, in: folder)
        let warmup = Self.milliseconds(coldStart.duration(to: .now))
        var times = [Double]()
        var accepted = [Double]()
        var groups = [String: Score]()
        var processors = [String: Int]()
        var outcomes = [String: Int]()
        var fallbackCount = 0
        for sample in corpus.samples {
            try Task.checkCancellation()
            let (result, elapsed) = try await evaluate(sample, in: folder)
            if options.usesText {
                processors[result.processor.rawValue, default: 0] += 1
                outcomes[result.outcome.rawValue, default: 0] += 1
                if result.outcome == .approved { accepted.append(elapsed) }
                if result.outcome == .fallback { fallbackCount += 1 }
            }
            times.append(elapsed)
            groups[sample.language.rawValue, default: Score()].add(sample, output: result.text)
        }
        guard let warm = Timings(times) else { throw BenchError.corpus }
        return MeasurementSummary(
            engine: options.name, operation: options.operation.rawValue,
            textEngine: options.usesText ? options.settings.text.rawValue : nil,
            synthetic: corpus.synthetic, warmupMS: warmup, warm: warm,
            accepted: Timings(accepted), peakMLXBytes: MLX.Memory.peakMemory,
            fallbackCount: fallbackCount, processors: processors, outcomes: outcomes, groups: groups
        )
    }

    private func evaluate(_ sample: Corpus.Sample, in root: URL) async throws -> (Transcript, Double) {
        if !options.usesSpeech {
            let input = "um " + sample.reference
            let start = ContinuousClock.now
            let result = try await TranscriptProcessor(provider: engines).process(
                input, settings: options.settings)
            return (result, Self.milliseconds(start.duration(to: .now)))
        }
        let url = root.appendingPathComponent(sample.file)
        let metadata = try url.resourceValues(forKeys: [.isSymbolicLinkKey, .isRegularFileKey])
        guard metadata.isSymbolicLink == false, metadata.isRegularFile == true else { throw BenchError.corpus }
        let clip = try AudioIO.read(url)
        let start = ContinuousClock.now
        do {
            let output = try await engines.recognize(clip, settings: options.settings)
            return (output, Self.milliseconds(start.duration(to: .now)))
        } catch DictationError.silence {
            // An empty recognition is a complete miss in the error rate.
            return (Transcript(""), Self.milliseconds(start.duration(to: .now)))
        }
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        let components = duration.components
        return Double(components.seconds) * 1000 + Double(components.attoseconds) / 1e15
    }
}
