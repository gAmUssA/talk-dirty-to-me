import Foundation

public struct Corpus: Codable, Sendable {
    public enum Language: String, Codable, CaseIterable, Sendable {
        case english = "en"
        case russian = "ru"
        case ukrainian = "uk"
        case mixed
    }

    enum CodingKeys: String, CodingKey {
        case version, synthetic, samples
        case schemaVersion = "schema_version"
    }

    public struct Sample: Codable, Sendable {
        public let file: String
        public let language: Language
        public let reference: String
        public let switched: [String]

        public init(file: String, language: Language, reference: String, switched: [String]) {
            self.file = file
            self.language = language
            self.reference = reference
            self.switched = switched
        }
    }

    public let version: Int
    public let schemaVersion: Int?
    public let synthetic: Bool
    public let samples: [Sample]

    public init(synthetic: Bool, samples: [Sample]) {
        self.version = 1
        self.schemaVersion = samples.contains { $0.language == .ukrainian } ? 3 : 2
        self.synthetic = synthetic
        self.samples = samples
    }

    public func validate() -> Bool {
        let requiresUkrainian = samples.contains { $0.language == .ukrainian }
        guard version == 1, requiresUkrainian ? schemaVersion == 3 : (schemaVersion == nil || schemaVersion == 2),
            !samples.isEmpty,
            Set(samples.map(\.file)).count == samples.count
        else { return false }
        return samples.allSatisfy { sample in
            guard !sample.file.isEmpty, !sample.file.hasPrefix("."), !sample.file.contains("/"),
                !Score.tokens(sample.reference).isEmpty
            else { return false }
            if sample.language == .mixed {
                guard TranscriptRules.languages(sample.reference).isSuperset(of: ["en", "ru"]),
                    !sample.switched.isEmpty
                else { return false }
            }
            return sample.switched.allSatisfy { term in
                !Score.tokens(term).isEmpty && Score.contains(sample.reference, term: term)
            }
        }
    }
}

public struct Score: Codable, Sendable {
    public private(set) var clips = 0
    public private(set) var words = 0
    public private(set) var edits = 0
    public private(set) var switched = 0
    public private(set) var retained = 0

    public init() {}

    public mutating func add(_ sample: Corpus.Sample, output: String) {
        let reference = Self.tokens(sample.reference)
        let transcript = Self.tokens(output)
        clips += 1
        words += reference.count
        edits += Self.distance(reference, transcript)
        switched += sample.switched.count
        retained += sample.switched.filter { Self.contains(output, term: $0) }.count
    }

    static func tokens(_ value: String) -> [String] {
        value.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    static func contains(_ transcription: String, term: String) -> Bool {
        let input = tokens(transcription)
        let phrase = tokens(term)
        guard !phrase.isEmpty, input.count >= phrase.count else { return false }
        return (0...input.count - phrase.count).contains { input[$0...].starts(with: phrase) }
    }

    static func distance(_ reference: [String], _ result: [String]) -> Int {
        var row = Array(0...result.count)
        for (index, word) in reference.enumerated() {
            var next = [index + 1]
            for (offset, candidate) in result.enumerated() {
                next.append(
                    min(next[offset] + 1, row[offset + 1] + 1, row[offset] + (word == candidate ? 0 : 1)))
            }
            row = next
        }
        return row[result.count]
    }
}

public struct Timings: Codable, Sendable {
    public let count: Int
    public let minMS: Double
    public let medianMS: Double
    public let p95MS: Double
    public let maxMS: Double

    public init?(_ milliseconds: [Double]) {
        guard !milliseconds.isEmpty, milliseconds.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
        let values = milliseconds.sorted()
        count = values.count
        minMS = values[0]
        maxMS = values[count - 1]
        medianMS = (values[(count - 1) / 2] + values[count / 2]) / 2
        p95MS = values[Int(ceil(Double(count) * 0.95)) - 1]
    }
}
