import DictationKit
import Foundation

@MainActor
struct DictationOutput {
    private enum Destination {
        case editor(TextInsertionService.Destination)
        case practice
    }

    private var active: (id: UUID, destination: Destination)?
    private(set) var sample: Transcript?
    private(set) var issue: String?
    var pending: String?

    var practicing: Bool {
        if case .practice = active?.destination { return true }
        return false
    }

    mutating func start(
        _ request: UUID, practice: Bool, capture: () -> TextInsertionService.Destination
    ) -> Bool {
        guard active == nil else { return false }
        if practice {
            clearSample()
            active = (request, .practice)
        } else {
            pending = nil
            let target = capture()
            if case .secure = target { return false }
            active = (request, .editor(target))
        }
        return true
    }

    mutating func receive(_ transcript: Transcript, for request: UUID) -> TextInsertionService.Destination? {
        guard let active, active.id == request else { return nil }
        switch active.destination {
        case .editor(let destination): return destination
        case .practice:
            sample = transcript
            return nil
        }
    }

    mutating func feedback(for result: Transcript, outcome: InsertionResult) -> Feedback.Display {
        switch outcome {
        case .inserted, .pastePosted:
            return result.notice.map(Feedback.Display.message) ?? .hidden
        case .accessRequired:
            pending = result.text
            return .accessRequired(copy: true, notice: result.notice)
        case .manual(let reason):
            pending = result.text
            return .copy([reason, result.notice].compactMap { $0 }.joined(separator: " "))
        case .blocked:
            return .message("Secure field detected. Dictation discarded.")
        }
    }

    mutating func reviewPaste(_ result: Transcript, brief: Bool) -> Feedback.Display {
        pending = result.text
        let message =
            brief
            ? "Paste sent. Check the destination before copying."
            : "Couldn’t confirm the paste. Check the field before copying."
        return .copy([message, result.notice].compactMap { $0 }.joined(separator: " "), brief: brief)
    }

    mutating func end(_ request: UUID, display: Feedback.Display) {
        guard active?.id == request else { return }
        if practicing, case .message(let error) = display { issue = error }
        active = nil
    }

    mutating func clearSample() {
        sample = nil
        issue = nil
    }
}
