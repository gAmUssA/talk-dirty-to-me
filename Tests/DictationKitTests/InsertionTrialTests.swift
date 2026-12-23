import Testing

@testable import DictationKit

@Test func deliveryBenchmarkUsesBothActualWritesAndConfirmation() {
    func classify(
        _ actual: String, writes: Int = 1, other: Bool = false, confirmed: Bool = true
    ) -> InsertionTrial.Outcome {
        InsertionTrial.classify(
            expected: "Go 🏔", actual: actual, writes: writes, otherChanged: other, confirmed: confirmed)
    }
    #expect(classify("Go 🏔") == .confirmed)
    #expect(classify("Go 🏔", confirmed: false) == .unconfirmed)
    #expect(classify("Go 🏔", writes: 2) == .duplicate)
    #expect(classify("Go 🏔Go 🏔") == .duplicate)
    #expect(classify("Go 🏔", other: true) == .wrongTarget)
    #expect(classify("", writes: 0) == .missed)
    #expect(classify("Go") == .missed)
}
