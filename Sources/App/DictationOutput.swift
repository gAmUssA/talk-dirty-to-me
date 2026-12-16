import DictationKit
import Foundation

@MainActor
struct DictationOutput {
    private enum Destination {
        case editor(TextInsertionService.Destination)
        case practice
    }

    private var active: (id: UUID, destination: Destination)?
    private(set) var historyReceipt: HistoryReceipt?
    struct PendingText {
        let text: String
        let consent: UUID?
        let historyReceipt: HistoryReceipt?
        var pasteReminder: String?
    }

    private var waiting: PendingText?
    private var previousPending: PendingText?
    private(set) var sample: Transcript?
    private(set) var canTeachSpelling = false
    private(set) var issue: String?
    var pending: String? { waiting?.text }
    var pasteReminder: String? { waiting?.pasteReminder }

    var practicing: Bool {
        if case .practice = active?.destination { return true }
        return false
    }

    func recordingTarget(allowPaste: Bool) -> RecordingTarget? {
        switch active?.destination {
        case .practice: .practice
        case .editor(let destination): .delivery(destination.plan(allowPaste: allowPaste))
        case nil: nil
        }
    }

    mutating func start(
        _ request: UUID, practice: Bool, history: DictationHistory? = nil,
        capture: () -> TextInsertionService.Destination
    ) -> Bool {
        guard active == nil else { return false }
        if practice {
            clearSample()
            active = (request, .practice)
        } else {
            let target = capture()
            guard target.recordingBlock == nil else { return false }
            historyReceipt = history?.receipt(for: request)
            previousPending = waiting
            waiting = nil
            active = (request, .editor(target))
        }
        return true
    }

    mutating func receive(
        _ transcript: Transcript, for request: UUID, allowsVocabulary: Bool = false
    ) -> TextInsertionService.Destination? {
        guard let active, active.id == request else { return nil }
        switch active.destination {
        case .editor(let destination): return destination
        case .practice:
            sample = transcript
            canTeachSpelling = allowsVocabulary && transcript.outcome != .fallback
            return nil
        }
    }

    mutating func feedback(
        for result: Transcript, outcome: InsertionResult, consent: UUID? = nil
    ) -> Feedback.Display {
        switch outcome {
        case .inserted, .pastePosted:
            if outcome == .inserted { historyReceipt?.confirm(result.text) }
            previousPending = nil
            return result.notice.map(Feedback.Display.message) ?? .hidden
        case .accessRequired:
            waiting = PendingText(text: result.text, consent: consent, historyReceipt: historyReceipt)
            return .accessRequired(copy: true, notice: result.notice)
        case .manual(let reason):
            waiting = PendingText(text: result.text, consent: consent, historyReceipt: historyReceipt)
            return .copy([reason, result.notice].compactMap { $0 }.joined(separator: " "))
        case .blocked:
            return .message("Dictation discarded because the destination could no longer be verified.")
        }
    }

    mutating func reviewPaste(
        _ result: Transcript, issue: PasteIssue, terminalPane: Bool, consent: UUID? = nil,
        receipt: HistoryReceipt? = nil
    ) -> Feedback.Display? {
        if case .clipboard(let message) = issue { return waiting == nil ? .message(message) : nil }
        let place = terminalPane ? "pane" : "field"
        waiting = PendingText(
            text: result.text, consent: consent, historyReceipt: receipt,
            pasteReminder: "Paste sent. Check the original \(place) first.")
        // Leave the panel closed or preserve an existing notice when only terminal caret evidence is missing.
        if terminalPane && issue == .checkPaste { return nil }
        let brief = terminalPane || issue == .checkPaste
        let message: String
        if terminalPane {
            message = "Paste sent. Check the original pane before copying."
        } else if brief {
            message = "Paste sent. Check the destination before copying."
        } else {
            message = "Couldn’t confirm the paste. Check the field before copying."
        }
        return .copy([message, result.notice].compactMap { $0 }.joined(separator: " "), brief: brief)
    }

    mutating func end(_ request: UUID, display: Feedback.Display) {
        guard active?.id == request else { return }
        if practicing, case .message(let error) = display { issue = error }
        if waiting == nil { waiting = previousPending }
        previousPending = nil
        historyReceipt = nil
        active = nil
    }

    @discardableResult
    mutating func copyPending(using write: (String) throws -> Void) throws -> PendingText? {
        guard active == nil, let waiting else { return nil }
        try write(waiting.text)
        waiting.historyReceipt?.confirm(waiting.text)
        self.waiting = nil
        return waiting
    }

    mutating func discardPending() {
        waiting = nil
        previousPending = nil
    }

    mutating func updateSample(using settings: Preferences) {
        guard canTeachSpelling, active == nil else { return }
        sample = sample?.applyingVocabulary(settings)
    }

    mutating func clearSample() {
        sample = nil
        canTeachSpelling = false
        issue = nil
    }
}
