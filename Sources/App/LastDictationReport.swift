import DictationKit
import Foundation
import Observation

struct DictationReport: Identifiable, Equatable {
    struct Context: Equatable {
        let id: UUID
        let field: EditorDiagnostic.Field?
        let model: SpeechEngine
    }

    enum Outcome: Equatable {
        case inserted, waiting, pasted, checkPaste, unconfirmedPaste
        case copy(DeliveryReceipt.Reason)
        case processing(DictationError?)
    }

    let context: Context
    let elapsed: Duration
    let attemptedDirect: Bool
    var outcome: Outcome
    var restorationFailed = false
    var id: UUID { context.id }

    var title: String {
        switch outcome {
        case .inserted: "Insertion confirmed"
        case .waiting: "Paste sent. Checking the cursor…"
        case .pasted: "Paste confirmed"
        case .checkPaste: "Paste sent. Check the destination"
        case .unconfirmedPaste: "Paste could not be confirmed"
        case .copy(.unconfirmed), .copy(.writeFailed): "Insertion could not be confirmed"
        case .copy: "Copy offered"
        case .processing: "Transcription stopped"
        }
    }

    var reason: String? {
        switch outcome {
        case .inserted, .waiting, .pasted: nil
        case .checkPaste: "The editor can’t reliably confirm cursor movement"
        case .unconfirmedPaste: "Couldn’t verify the cursor after paste"
        case .copy(let reason): reason.summary
        case .processing(.silence): "No speech detected"
        case .processing(.invalidAudio), .processing(.tooLong): "No usable audio"
        case .processing(.unavailable), .processing(.missingSpeech), .processing(.languageUnavailable):
            "Model or language unavailable"
        case .processing(.busy): "Model busy"
        case .processing(.noMic), .processing(.channelUnavailable): "Input unavailable"
        case .processing(nil): "Processing failed"
        }
    }

    var attempt: String {
        switch outcome {
        case .waiting, .pasted, .checkPaste, .unconfirmedPaste:
            attemptedDirect ? "Direct insertion, then temporary paste" : "Temporary paste"
        default: attemptedDirect ? "Direct insertion" : "None"
        }
    }

    var facts: [(label: String, value: String)] {
        let time = elapsed.components
        let milliseconds = time.seconds * 1_000 + time.attoseconds / 1_000_000_000_000_000
        var rows = [
            ("Editor", context.field?.label ?? "No verified editor"),
            ("Attempt", attempt)
        ]
        if let reason { rows.append(("Reason", reason)) }
        if restorationFailed { rows.append(("Clipboard", "Restoration failed")) }
        if case .processing = outcome {
            rows.append(("Selected model", context.model.name))
        } else {
            rows.append(("Speech model", context.model.name))
        }
        rows.append(("Processing", "\(milliseconds) ms"))
        return rows
    }

    var text: String {
        let lines = facts.map { "\($0.label) · \($0.value)" }
        return ([EditorReport.header(), "Last dictation · \(title)"] + lines).joined(separator: "\n")
    }
}

extension DeliveryReceipt.Reason {
    fileprivate var summary: String {
        switch self {
        case .editor(let issue): issue.reason
        case .accessChanged: "Typing access changed"
        case .noEditor: "No editable field"
        case .singleLine: "This destination requires one line without control characters"
        case .pasteDisabled: "Temporary paste is off"
        case .pasteSetup: "Couldn’t prepare the paste shortcut"
        case .clipboardChanged: "The clipboard changed before paste"
        case .clipboard(.unavailable): "Couldn’t preserve the clipboard"
        case .clipboard(.busy): "Another paste was finishing"
        case .clipboard(.write): "Couldn’t write to the clipboard"
        case .clipboard(.restore): "Couldn’t restore the clipboard"
        case .writeFailed: "The editor returned a write error"
        case .unconfirmed: "Couldn’t verify the cursor after insertion"
        }
    }
}

@MainActor @Observable
final class LastDictationReport {
    private var pending: DictationReport.Context?
    private(set) var current: DictationReport?
    private(set) var copyState = EditorReview.CopyState.ready
    var isPresented = false

    func begin(_ id: UUID, field: EditorDiagnostic.Field?, model: SpeechEngine) {
        clear()
        pending = DictationReport.Context(id: id, field: field, model: model)
    }

    func finish(_ id: UUID, elapsed: Duration, direct: Bool, delivery: DeliveryReceipt.Outcome) {
        switch delivery {
        case .blocked, .blockedAndRestoreFailed: clear(id)
        case .inserted: publish(id, elapsed: elapsed, direct: direct, outcome: .inserted)
        case .pastePosted: publish(id, elapsed: elapsed, direct: direct, outcome: .waiting)
        case .copy(let reason): publish(id, elapsed: elapsed, direct: direct, outcome: .copy(reason))
        }
    }

    func failed(_ id: UUID, elapsed: Duration, problem: DictationError?) {
        publish(id, elapsed: elapsed, direct: false, outcome: .processing(problem))
    }

    private func publish(_ id: UUID, elapsed: Duration, direct: Bool, outcome: DictationReport.Outcome) {
        guard let context = pending, context.id == id else { return }
        pending = nil
        current = DictationReport(context: context, elapsed: elapsed, attemptedDirect: direct, outcome: outcome)
    }

    func review(_ id: UUID, verification: PasteReview.Verification, restorationFailed: Bool) {
        guard current?.id == id, current?.outcome == .waiting else { return }
        switch verification {
        case .blocked: return clear(id)
        case .confirmed: current?.outcome = .pasted
        case .checkPaste: current?.outcome = .checkPaste
        case .unconfirmed: current?.outcome = .unconfirmedPaste
        }
        current?.restorationFailed = restorationFailed
    }

    func present(_ id: UUID) {
        guard current?.id == id else { return }
        copyState = .ready
        isPresented = true
    }

    func copy(_ id: UUID, using write: (String) throws(ClipboardFailure) -> Void) {
        guard isPresented, let current, current.id == id, current.outcome != .waiting else { return }
        do {
            try write(current.text)
            copyState = .copied
        } catch { copyState = .failed }
    }

    func abandon(_ id: UUID) {
        if pending?.id == id { pending = nil }
    }

    func clear(_ id: UUID? = nil) {
        guard id == nil || current?.id == id || pending?.id == id else { return }
        pending = nil
        current = nil
        isPresented = false
        copyState = .ready
    }
}
