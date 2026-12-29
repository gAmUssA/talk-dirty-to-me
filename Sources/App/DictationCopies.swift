import Foundation

extension DictationCoordinator {
    func copyDictationReport(_ id: UUID) {
        guard canCheckEditor else { return }
        reports.copy(id, using: insertion.copy)
    }

    func copyEditorReport(_ id: UUID) {
        guard canCheckEditor else { return }
        feedback.copyReport(id, using: insertion.copy)
    }

    func copyLatest() {
        guard !busy, preferences.value.copyLast != nil else { return }
        guard !insertion.pasteInFlight else {
            feedback.present(.message("Paste is finishing. Try Copy Last again."))
            return
        }
        if canCopy {
            copy()
            return
        }
        do {
            let copied = try last.copy(using: insertion.copy)
            feedback.present(.message(copied ? "Copied the last dictation." : "No recent dictation to copy."))
        } catch { feedback.present(.message(error.localizedDescription)) }
    }

    func copyHistory(_ id: UUID) -> Bool {
        guard !busy, !insertion.pasteInFlight else {
            history.notice = "Wait for dictation to finish, then copy again."
            return false
        }
        do {
            try history.copy(id, using: insertion.copy)
            history.notice = nil
            return true
        } catch {
            history.notice = error.localizedDescription
            return false
        }
    }
}
