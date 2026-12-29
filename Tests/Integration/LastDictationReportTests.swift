import AppKit
import DictationKit
import Testing

@MainActor @Test func reportDescribesActualAttemptsAndLeavesOutPrivateInputs() throws {
    let reports = LastDictationReport()
    let request = UUID()
    reports.begin(request, field: .web, model: .gigaamDev10K)
    #expect(reports.current == nil)
    reports.finish(request, elapsed: .milliseconds(236), direct: true, delivery: .pastePosted)
    let waiting = try #require(reports.current)
    #expect(waiting.outcome == .waiting)
    #expect(waiting.text.contains("Direct insertion, then temporary paste"))
    #expect(!waiting.text.contains("confirmed"))
    reports.present(request)
    reports.copy(request) { _ in Issue.record("Paste has not been verified yet") }
    reports.review(request, verification: .confirmed, restorationFailed: true)
    let report = try #require(reports.current)
    #expect(report.outcome == .pasted)
    #expect(report.text.contains("Paste confirmed"))
    #expect(!report.text.contains(request.uuidString))
    #expect(!report.text.contains("PRIVATE"))
    #expect(!report.text.contains("Planned"))
    #expect(
        report.text.split(separator: "\n").dropFirst() == [
            "Last dictation · Paste confirmed", "Editor · Web editor",
            "Attempt · Direct insertion, then temporary paste", "Clipboard · Restoration failed",
            "Speech model · \(SpeechEngine.gigaamDev10K.name)", "Processing · 236 ms"
        ])
    reports.review(request, verification: .unconfirmed, restorationFailed: false)
    #expect(reports.current == report)
}

@MainActor @Test func reportIgnoresStaleFinishesReviewsAndClearedRequests() throws {
    let reports = LastDictationReport()
    let old = UUID()
    let request = UUID()
    reports.begin(old, field: .terminal, model: .whisper)
    reports.begin(request, field: .textField, model: .gigaam)
    reports.finish(old, elapsed: .seconds(1), direct: true, delivery: .inserted)
    reports.failed(old, elapsed: .seconds(1), problem: .silence)
    reports.clear(old)
    #expect(reports.current == nil)
    reports.finish(request, elapsed: .seconds(2), direct: false, delivery: .pastePosted)
    reports.review(old, verification: .blocked, restorationFailed: false)
    reports.review(old, verification: .confirmed, restorationFailed: false)
    #expect(reports.current?.outcome == .waiting)
    reports.clear(request)
    reports.review(request, verification: .confirmed, restorationFailed: false)
    reports.finish(request, elapsed: .seconds(1), direct: true, delivery: .inserted)
    #expect(reports.current == nil)
    reports.begin(old, field: nil, model: .appleEnglish)
    reports.abandon(old)
    reports.failed(old, elapsed: .seconds(1), problem: .unavailable)
    #expect(reports.current == nil)
}

@MainActor @Test func reportSuppressesProtectedDestinationsEvenAfterPosting() throws {
    let reports = LastDictationReport()
    for outcome in [DeliveryReceipt.Outcome.blocked, .blockedAndRestoreFailed, .pastePosted] {
        let request = UUID()
        reports.begin(request, field: .textArea, model: .gigaamDev)
        reports.finish(request, elapsed: .milliseconds(125), direct: false, delivery: outcome)
        if outcome == .pastePosted {
            reports.present(request)
            #expect(reports.isPresented)
            reports.review(request, verification: .blocked, restorationFailed: false)
        }
        #expect(reports.current == nil)
        #expect(!reports.isPresented)
        reports.copy(request) { _ in Issue.record("No report should be available") }
    }
}

@MainActor @Test func reportGivesEachCopyFallbackASpecificFixedReason() throws {
    let reports = LastDictationReport()
    let issues: [EditorIssue] = [.focus, .browser, .changed, .accessibility, .readOnly, .selection, .inaccessible]
    let obstacles: [DeliveryReceipt.Reason] =
        issues.map(DeliveryReceipt.Reason.editor) + [
            .accessChanged, .noEditor, .singleLine, .pasteDisabled, .pasteSetup, .clipboardChanged,
            .clipboard(.unavailable), .clipboard(.busy), .clipboard(.write), .clipboard(.restore),
            .writeFailed, .unconfirmed
        ]
    var reasons = Set<String>()
    for cause in obstacles {
        let request = UUID()
        let write = cause == .unconfirmed || cause == .writeFailed
        reports.begin(request, field: write ? .custom : nil, model: .whisper)
        reports.finish(request, elapsed: .microseconds(1_234_999), direct: write, delivery: .copy(cause))
        let report = try #require(reports.current)
        let reason = try #require(report.reason)
        #expect(reasons.insert(reason).inserted)
        #expect(report.text.contains("Processing · 1234 ms"))
        #expect(report.text.contains("Reason · \(reason)"))
        #expect(report.text.contains(write ? "Editor · Custom editor" : "Editor · No verified editor"))
        #expect(report.attempt == (write ? "Direct insertion" : "None"))
        #expect(report.title == (write ? "Insertion could not be confirmed" : "Copy offered"))
    }
}

@MainActor @Test func reportSeparatesTranscriptionProblemsFromDeliveryFailures() throws {
    let reports = LastDictationReport()
    let problems: [DictationError?] = [
        .silence, .invalidAudio, .tooLong, .busy, .unavailable, .missingSpeech,
        .languageUnavailable, .noMic, .channelUnavailable, nil
    ]
    for problem in problems {
        let request = UUID()
        reports.begin(request, field: .search, model: .appleEnglish)
        reports.failed(request, elapsed: .milliseconds(87), problem: problem)
        let report = try #require(reports.current)
        #expect(report.attempt == "None")
        #expect(report.reason != nil)
        #expect(report.text.contains("Selected model"))
        #expect(!report.text.contains("Speech model"))
        #expect(!report.text.contains("Copy offered"))
    }
}

@MainActor @Test func reportCopyRequiresPreviewAndCannotReplaceANewerReport() throws {
    let reports = LastDictationReport()
    let request = UUID()
    reports.begin(request, field: .textArea, model: .qwen17)
    reports.finish(request, elapsed: .seconds(1), direct: true, delivery: .inserted)
    reports.copy(request) { _ in Issue.record("No review") }
    reports.present(request)
    reports.copy(request) { _ throws(ClipboardFailure) in throw .busy }
    #expect(reports.copyState == .failed)
    let report = try #require(reports.current)
    #expect(report.title == "Insertion confirmed")
    #expect(report.reason == nil)
    var written = ""
    reports.copy(request) { written = $0 }
    #expect(reports.copyState == .copied)
    #expect(written == report.text)
    let newer = UUID()
    reports.begin(newer, field: .web, model: .parakeet)
    reports.finish(newer, elapsed: .seconds(2), direct: false, delivery: .pastePosted)
    reports.review(newer, verification: .unconfirmed, restorationFailed: false)
    reports.present(request)
    #expect(!reports.isPresented)
    reports.present(newer)
    reports.copy(request) { _ in Issue.record("Copied a different result") }
    reports.clear(request)
    #expect(reports.current?.outcome == .unconfirmedPaste)
    #expect(reports.current?.attempt == "Temporary paste")
    #expect(reports.current?.reason != nil)
}

@MainActor @Test(arguments: [false, true])
func lastReportMenuAndOverviewPreviewOnlyWhatTheyCopy(fromMenu: Bool) async throws {
    let storage = HistoryFixture()
    defer { storage.cleanup() }
    var output = DictationOutput()
    _ = output.feedback(for: Transcript("PRIVATE pending"), outcome: .accessRequired)
    let fixture = try GuideFixture(checkInsertion: { true }, output: output, historyFixture: storage)
    defer { fixture.close() }
    let coordinator = fixture.coordinator
    coordinator.last.setEnabled(true)
    coordinator.last.remember("PRIVATE last", consent: coordinator.last.consent)
    let status = StatusMenu(coordinator: coordinator)
    defer { status.close() }
    let title = "Last Dictation Report…"
    #expect(status.menu.item(withTitle: title)?.isEnabled == false)
    let entry = UUID()
    let reports = coordinator.reports
    reports.begin(entry, field: .web, model: .gigaamDev10K)
    reports.finish(entry, elapsed: .milliseconds(347), direct: true, delivery: .pastePosted)
    reports.review(entry, verification: fromMenu ? .confirmed : .checkPaste, restorationFailed: false)
    let report = try #require(reports.current)
    let board = storage.board
    try #require(board.setString("PRIVATE clipboard", forType: .string))
    let generation = board.changeCount
    let window = fixture.settings.window
    window.appearance = NSAppearance(named: fromMenu ? .aqua : .darkAqua)
    let view = try await showTestWindow(fixture)
    let sheet = try await reportSheet(fixture, status: status, fromMenu: fromMenu, view: view, report: report)
    try capture(sheet, name: fromMenu ? "LastReport-light" : "LastReport-dark")
    #expect(control("report.outcome", in: sheet) != nil)
    #expect(sheet.bounds.height <= window.contentMinSize.height)
    #expect(reports.isPresented)
    #expect(board.changeCount == generation)
    try await pressTestButton("report.copy", in: sheet)
    #expect(reports.copyState == .copied)
    #expect(board.string(forType: .string) == report.text)
    #expect(!report.text.contains("PRIVATE"))
    try await pressTestButton(fromMenu ? "report.clear" : "report.done", in: sheet)
    #expect(!reports.isPresented)
    #expect(reports.current == (fromMenu ? nil : report))
    #expect(coordinator.output.pending == "PRIVATE pending")
    let available = try coordinator.last.copy { text in #expect(text == "PRIVATE last") }
    #expect(available)
    #expect(coordinator.history.matching("").isEmpty)
    #expect(board.string(forType: .string) == report.text)
}

@MainActor private func reportSheet(
    _ fixture: GuideFixture, status: StatusMenu, fromMenu: Bool, view: NSView, report: DictationReport
) async throws -> NSView {
    let window = fixture.settings.window
    if fromMenu {
        fixture.settings.navigation.page = .dictation
        status.openSettings = { fixture.settings.navigation.page = $0 }
        status.menuNeedsUpdate(status.menu)
        let item = try #require(status.menu.item(withTitle: "Last Dictation Report…"))
        #expect(item.isEnabled)
        #expect(item.subtitle == report.title)
        status.menu.performActionForItem(at: status.menu.index(of: item))
        #expect(fixture.settings.navigation.page == .overview)
    } else {
        try await pressTestButton("overview.report", in: view)
    }
    let deadline = ContinuousClock.now + .seconds(6)
    while window.attachedSheet?.contentView == nil && ContinuousClock.now < deadline { await Task.yield() }
    let sheet = try #require(window.attachedSheet?.contentView)
    return sheet
}
