import AppKit
import DictationKit
import Foundation
import Testing

@Test func deliveryTimingSeparatesFailedAttemptsFromConfirmedDurations() throws {
    let options = try Options(arguments: ["delivery", "parakeet", "manifest.json"])
    #expect(options.operation == .delivery && options.settings.splitAtPauses)
    #expect(throws: BenchError.usage) { try Options(arguments: ["delivery", "parakeet"]) }
    let start = ContinuousClock.now
    var results = DeliveryMeasurements()
    #expect(throws: BenchError.corpus) {
        try results.summary(engine: options.name, synthetic: true, fieldSwitchBlocked: true)
    }
    #expect(throws: InsertionTrial.Failure.state) {
        try results.record(.confirmed, release: start, recognized: start.advanced(by: .seconds(1)), end: start)
    }
    let recognized = start.advanced(by: .milliseconds(40))
    for issue in [InsertionTrial.Outcome.missed, .wrongTarget, .duplicate, .unconfirmed] {
        try results.record(issue, release: start, recognized: recognized, end: start.advanced(by: .seconds(1)))
    }
    let failed = try results.summary(engine: options.name, synthetic: false, fieldSwitchBlocked: true)
    #expect(failed.confirmed == 0 && failed.releaseToConfirmation == nil && failed.insertion == nil)
    for elapsed in [50, 60, 70] {
        try results.record(
            .confirmed, release: start, recognized: recognized, end: start.advanced(by: .milliseconds(elapsed)))
    }
    let summary = try results.summary(engine: options.name, synthetic: false, fieldSwitchBlocked: true)
    #expect(summary.attempts == 7 && summary.recognition.count == 7)
    #expect(summary.confirmed == 3 && summary.insertion?.count == 3)
    #expect(summary.missed == 1 && summary.unconfirmed == 1)
    #expect(summary.wrongTarget == 1 && summary.duplicate == 1)
    #expect(summary.recognition.medianMS == 40 && summary.insertion?.medianMS == 20)
    #expect(summary.releaseToConfirmation?.medianMS == 60)
    #expect(summary.releaseToConfirmation?.p95MS == 70)
    let data = try JSONEncoder().encode(summary)
    let json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    #expect(json["schema_version"] as? Int == 1)
    #expect(json["engine"] as? String == "parakeet")
    #expect(json["synthetic"] as? Bool == false)
    #expect(json["fieldSwitchBlocked"] as? Bool == true)
    #expect(json.count == 13)
}

@MainActor @Test func deliveryTrialCoversBothFieldsAndStopsOnKeyboardInput() throws {
    NSApplication.shared.finishLaunching()
    let trial = InsertionTrial()
    defer { trial.close() }
    let host = try #require(NSApp.windows.first { $0.title == "DictationBench" })
    let content = try #require(host.contentView)
    let fields = content.subviews.compactMap { $0 as? NSTextView }
    try #require(fields.count == 2)
    let cover = try #require(content.subviews.last as? NSBox)
    for field in fields {
        #expect(cover.frame.contains(field.frame))
        field.string = "Sample words"
    }
    try capture(content, name: "delivery-window")
    let key = try #require(
        NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: host.windowNumber,
            context: nil, characters: "a", charactersIgnoringModifiers: "a", isARepeat: false, keyCode: 0))
    host.sendEvent(key)
    #expect(!host.isVisible)
    #expect(fields.allSatisfy { $0.string == "Sample words" })
    #expect(throws: InsertionTrial.Failure.focus) { try trial.begin(Preferences()) }
}
