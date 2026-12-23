import AppKit
import DictationKit

struct DeliverySummary: Encodable {
    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case engine, synthetic, attempts, confirmed, missed, duplicate, wrongTarget, unconfirmed
        case recognition, insertion, releaseToConfirmation, fieldSwitchBlocked
    }

    let schemaVersion = 1
    let engine: String
    let synthetic: Bool
    let attempts: Int
    let confirmed: Int
    let missed: Int
    let duplicate: Int
    let wrongTarget: Int
    let unconfirmed: Int
    let recognition: Timings
    let insertion: Timings?
    let releaseToConfirmation: Timings?
    let fieldSwitchBlocked: Bool
}

struct DeliveryMeasurements {
    private var recognition = [Double]()
    private var insertion = [Double]()
    private var total = [Double]()
    private var outcomes = [InsertionTrial.Outcome: Int]()

    mutating func record(
        _ outcome: InsertionTrial.Outcome, release: ContinuousClock.Instant,
        recognized: ContinuousClock.Instant, end: ContinuousClock.Instant
    ) throws {
        guard release <= recognized, recognized <= end else { throw InsertionTrial.Failure.state }
        outcomes[outcome, default: 0] += 1
        recognition.append(Self.milliseconds(release.duration(to: recognized)))
        if outcome == .confirmed {
            insertion.append(Self.milliseconds(recognized.duration(to: end)))
            total.append(Self.milliseconds(release.duration(to: end)))
        }
    }

    func summary(engine: String, synthetic: Bool, fieldSwitchBlocked: Bool) throws -> DeliverySummary {
        guard let times = Timings(recognition) else { throw BenchError.corpus }
        return DeliverySummary(
            engine: engine, synthetic: synthetic, attempts: recognition.count, confirmed: total.count,
            missed: outcomes[.missed, default: 0], duplicate: outcomes[.duplicate, default: 0],
            wrongTarget: outcomes[.wrongTarget, default: 0], unconfirmed: outcomes[.unconfirmed, default: 0],
            recognition: times, insertion: Timings(insertion), releaseToConfirmation: Timings(total),
            fieldSwitchBlocked: fieldSwitchBlocked)
    }

    private static func milliseconds(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
    }
}

enum DeliveryProbe {
    @MainActor static func run(options: Options, store: ModelStore) async throws -> DeliverySummary {
        let corpus = try JSONDecoder().decode(Corpus.self, from: Data(contentsOf: options.manifest))
        guard corpus.validate(), let first = corpus.samples.first else { throw BenchError.corpus }
        let source = options.manifest.deletingLastPathComponent().resolvingSymlinksInPath()
        try await options.validate(store: store)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.finishLaunching()
        let trial = InsertionTrial()
        defer { trial.close() }
        try await trial.verifyFieldSwitch()
        let engines = LocalEngines(store: store)
        if let notice = try await engines.prepare(options.settings) {
            FileHandle.standardError.write(Data((notice + "\n").utf8))
        }
        _ = try await recognize(first.audio(in: source), engines: engines, settings: options.settings)
        var metrics = DeliveryMeasurements()
        for sample in corpus.samples {
            try Task.checkCancellation()
            let clip = try sample.audio(in: source)
            try trial.begin(options.settings)
            let start = try trial.release()
            let text = try await recognize(clip, engines: engines, settings: options.settings)
            let recognized = ContinuousClock.now
            let result = try await trial.finish(text)
            try metrics.record(result.outcome, release: start, recognized: recognized, end: result.end)
        }
        return try metrics.summary(engine: options.name, synthetic: corpus.synthetic, fieldSwitchBlocked: true)
    }

    private static func recognize(
        _ clip: AudioClip, engines: LocalEngines, settings: Preferences
    ) async throws -> String {
        do {
            return try await engines.recognize(clip, settings: settings).text
        } catch DictationError.silence {
            return ""
        }
    }
}
