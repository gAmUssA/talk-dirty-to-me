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
    public func inspectEditor(allowPaste: Bool) -> (diagnostic: EditorDiagnostic, application: String?) {
        let result = Inspection(foreground(), allowPaste: allowPaste)
        return (result.diagnostic, result.application)
    }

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
        inspect(foreground(), allowPaste: allowPaste, completion: completion)
    }

    /// A late browser field is evidence for Check Editor only. Never return a writable target here.
    public func diagnoseWhenReady(
        allowPaste: Bool, completion: @escaping @MainActor (EditorDiagnostic, String?) -> Void
    ) -> Task<Void, Never>? {
        let first = checkForeground()
        guard case .unavailable(.focus) = first.focus, let browser = first.browser else {
            return inspect(first.focus, allowPaste: allowPaste) { completion($0.diagnostic, $0.application) }
        }
        return Task {
            let focus = await recheck(browser)
            guard !Task.isCancelled else { return }
            let inspection = Inspection(focus, allowPaste: allowPaste)
            completion(inspection.diagnostic, inspection.application)
        }
    }

    private func recheck(_ browser: BrowserCheck) async -> FocusResult<AXUIElement> {
        guard !Task.isCancelled, browser.isCurrent() else { return .unavailable(.changed) }
        if let issue = await browser.wait() { return .unavailable(issue) }
        guard !Task.isCancelled, browser.isCurrent() else { return .unavailable(.changed) }
        let current = checkForeground()
        if case .unavailable(.focus) = current.focus, let next = current.browser {
            guard browser.pid == next.pid, browser.window == next.window else { return .unavailable(.changed) }
            return .unavailable(.browser)
        }
        guard let editor = current.focus.identified else { return current.focus }
        guard editor.state.pid == browser.pid, editor.window == browser.window, browser.isCurrent()
        else { return .unavailable(.changed) }
        guard !editor.secureInputActive else { return .unverifiedSecureInput(.signalChanged) }
        guard case .awaitingCaret = current.focus else { return current.focus }
        let resolved = await settle(editor)
        if case .found = resolved, !browser.isCurrent() { return .unavailable(.changed) }
        return resolved
    }

    private func inspect(
        _ first: FocusResult<AXUIElement>, allowPaste: Bool, completion: @escaping @MainActor (Inspection) -> Void
    ) -> Task<Void, Never>? {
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
