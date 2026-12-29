import Foundation

/// Only evidence of the write belongs here. No text, application identity, raw error or editor reference.
public struct DeliveryReceipt: Equatable, Sendable {
    public enum Outcome: Equatable, Sendable {
        case inserted, pastePosted, blocked, blockedAndRestoreFailed
        case copy(Reason)

        func restoringClipboard(using restore: () throws(ClipboardFailure) -> Void) -> Self {
            do {
                try restore()
                return self
            } catch {
                // A protected destination must still discard the text if restoration fails.
                return self == .blocked ? .blockedAndRestoreFailed : .copy(.clipboard(error))
            }
        }
    }

    public enum Reason: Equatable, Sendable {
        case editor(EditorIssue)
        case accessChanged, noEditor, singleLine, pasteDisabled, pasteSetup, clipboardChanged
        case clipboard(ClipboardFailure)
        case writeFailed, unconfirmed

        var message: String {
            switch self {
            case .editor(let issue): issue.message
            case .accessChanged: "Typing access changed. Copy this result and start again at your cursor."
            case .noEditor: "No editable field was available. Copy the text manually."
            case .singleLine: "Terminal and Spotlight input needs one line without control characters."
            case .pasteDisabled: "This field requires paste. Clipboard fallback is off."
            case .pasteSetup: "Could not prepare a paste."
            case .clipboardChanged: "The clipboard changed before paste. Copy the text when ready."
            case .clipboard(let failure): failure.localizedDescription
            case .writeFailed, .unconfirmed:
                "Insertion could not be confirmed. Check the destination before copying."
            }
        }
    }

    public let attemptedDirect: Bool
    public let outcome: Outcome

    init(_ outcome: Outcome, attemptedDirect: Bool = false) {
        self.outcome = outcome
        self.attemptedDirect = attemptedDirect
    }

    public var result: InsertionResult {
        switch outcome {
        case .inserted: .inserted
        case .pastePosted: .pastePosted
        case .blocked, .blockedAndRestoreFailed: .blocked
        case .copy(.editor(.accessibility)): .accessRequired
        case .copy(let reason): .manual(reason.message)
        }
    }
}

public struct PasteReview: Equatable, Sendable {
    public enum Verification: Equatable, Sendable {
        case confirmed, checkPaste, unconfirmed, blocked
    }

    public let verification: Verification
    public let restorationFailed: Bool

    @MainActor public func forward(
        confirmed: (@MainActor () -> Void)?, report: @MainActor (PasteIssue) -> Void
    ) {
        if restorationFailed { report(.clipboard(ClipboardFailure.restore.localizedDescription)) }
        switch verification {
        case .confirmed: confirmed?()
        case .blocked: break
        case .checkPaste: report(.checkPaste)
        case .unconfirmed: report(.unconfirmed)
        }
    }
}

extension TextInsertionService.Destination {
    public var field: EditorDiagnostic.Field? {
        guard case .editable(let target) = self else { return nil }
        return target.editor.field
    }
}
