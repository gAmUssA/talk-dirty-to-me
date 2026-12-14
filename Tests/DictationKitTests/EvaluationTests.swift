import Foundation
import Testing

@testable import DictationKit

private let mixed = Corpus.Sample(
    file: "one.caf", language: .mixed,
    reference: "проверь pull request сейчас", switched: ["pull request"])

@Test func scoringRequiresContiguousTermsInTheSameScript() {
    var score = Score()
    score.add(mixed, output: "Проверь pull request, сейчас!")
    score.add(mixed, output: "Проверь пул реквест сейчас.")
    score.add(mixed, output: "pull another request")
    score.add(mixed, output: "")
    #expect(score.clips == 4)
    #expect(score.words == 16)
    #expect(score.retained == 1)
    #expect(score.switched == 4)
    #expect(score.edits == 9)
    #expect(Score.distance([], ["added"]) == 1)
}

@Test func corpusRequiresUsableLocalSamples() {
    #expect(Corpus(synthetic: true, samples: [mixed]).validate())
    #expect(!Corpus(synthetic: false, samples: []).validate())
    #expect(!Corpus(synthetic: true, samples: [mixed, mixed]).validate())
    for file in ["../private.caf", "/tmp/test.wav", ""] {
        let sample = Corpus.Sample(file: file, language: .english, reference: "hello", switched: [])
        #expect(!Corpus(synthetic: false, samples: [sample]).validate())
    }
    let invalid = Corpus.Sample(file: "one.caf", language: .mixed, reference: "check", switched: [])
    #expect(!Corpus(synthetic: true, samples: [invalid]).validate())
}

@Test func reportsDistributionForAllMeasurements() throws {
    #expect(Timings([]) == nil)
    #expect(Timings([1, -1]) == nil)
    #expect(Timings([.infinity]) == nil)
    let times = try #require(Timings([4, 2, 3, 5, 1, 10]))
    #expect(times.minMS == 1)
    #expect(times.medianMS == 3.5)
    #expect(times.p95MS == 10)
    #expect(times.maxMS == 10)
}
