import ApplicationServices

extension FocusedEditor {
    func matchesIdentity(of other: Self) -> Bool {
        window != nil && sameControl(as: other) && webText == other.webText
            && secureInputActive == other.secureInputActive
            && state.customEditor == other.state.customEditor
            && state.sameField(as: other.state, sameElement: element == other.element)
    }
}

extension FocusResult where Element == AXUIElement {
    var destination: TextInsertionService.Destination {
        switch self {
        case .secure: .secure
        case .unverifiedSecureInput: .unverifiedSecureInput
        case .unavailable(let issue): .unavailable(issue)
        case .awaitingCaret: .unavailable(.selection)
        case .found(let editor): .editable(.init(editor: editor))
        }
    }
}

extension TextInsertionService {
    public struct Inspection {
        public let destination: Destination
        public let diagnostic: EditorDiagnostic
        public let application: String?

        @MainActor init(_ focus: FocusResult<AXUIElement>, allowPaste: Bool) {
            destination = focus.destination
            diagnostic = focus.diagnostic(allowPaste: allowPaste)
            if case .editable(let target) = destination {
                application = target.applicationName
            } else {
                application = nil
            }
        }
    }

    /// Take the first reading in the initiating event. Only an identified field missing its range can defer.
    public func inspectWhenReady(
        allowPaste: Bool, completion: @escaping @MainActor (Inspection) -> Void
    ) -> Task<Void, Never>? {
        let first = foreground()
        guard case .awaitingCaret(let pending) = first else {
            completion(Inspection(first, allowPaste: allowPaste))
            return nil
        }
        return Task {
            let result = await settle(pending)
            guard !Task.isCancelled else { return }
            completion(Inspection(result, allowPaste: allowPaste))
        }
    }

    func beforeDelivery(to destination: Destination) async -> Destination {
        let current = foreground()
        guard case .editable(let target) = destination, case .awaitingCaret(let pending) = current,
            pending.matchesIdentity(of: target.editor)
        else { return current.destination }
        return await settle(pending).destination
    }

    private func settle(_ pending: FocusedEditor<AXUIElement>) async -> FocusResult<AXUIElement> {
        guard !Task.isCancelled else { return .unavailable(.selection) }
        do {
            try await waitForCaret()
        } catch is CancellationError {
            return .unavailable(.selection)
        } catch {
            return .unavailable(.inaccessible)
        }
        guard !Task.isCancelled else { return .unavailable(.selection) }
        let current = foreground()
        guard case .found(let editor) = current else { return current }
        guard !editor.secureInputActive else { return .unverifiedSecureInput(.signalChanged) }
        guard pending.matchesIdentity(of: editor) else { return .unavailable(.changed) }
        // No original range was reported. Never authorize replacing a newly selected span.
        guard editor.state.selection?.length == 0 else { return .unavailable(.selection) }
        return current
    }
}
