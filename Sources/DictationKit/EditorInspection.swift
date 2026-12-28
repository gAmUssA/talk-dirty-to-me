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

    /// Resolve the destination during preparation, before the microphone starts.
    public func inspectWhenReady(
        allowPaste: Bool, completion: @escaping @MainActor (Inspection) -> Void
    ) -> Task<Void, Never>? {
        inspect(.recording(inputCounts()), allowPaste: allowPaste, completion: completion)
    }

    /// A diagnostic never supplies a destination for a later recording.
    public func diagnoseWhenReady(
        allowPaste: Bool, completion: @escaping @MainActor (EditorDiagnostic, String?) -> Void
    ) -> Task<Void, Never>? {
        inspect(.diagnostic, allowPaste: allowPaste) { completion($0.diagnostic, $0.application) }
    }

    private enum Purpose {
        case diagnostic
        case recording([UInt32])
        case delivery(FocusedEditor<AXUIElement>)
    }

    private func inspect(
        _ purpose: Purpose, allowPaste: Bool, completion: @escaping @MainActor (Inspection) -> Void
    ) -> Task<Void, Never>? {
        let first = checkForeground()
        let resolve: @MainActor () async -> FocusResult<AXUIElement>
        if case .unavailable(.focus) = first.focus, let browser = first.browser {
            resolve = { await self.recheck(browser, for: purpose) }
        } else if case .awaitingCaret(let pending) = first.focus {
            resolve = { await self.settle(pending) }
        } else {
            completion(Inspection(first.focus, allowPaste: allowPaste))
            return nil
        }
        return Task {
            let result = await resolve()
            guard !Task.isCancelled else { return }
            completion(Inspection(result, allowPaste: allowPaste))
        }
    }

    func beforeDelivery(to destination: Destination) async -> Destination {
        guard case .editable(let target) = destination else { return foreground().destination }
        let original = target.editor
        let canRecover = original.webText && !original.secureInputActive && original.state.selection?.length == 0
        let reading: BrowserCheck.Reading = canRecover ? checkForeground() : (foreground(), nil)
        if case .unavailable(.focus) = reading.focus, let browser = reading.browser, browser.contains(original) {
            return await recheck(browser, for: .delivery(original)).destination
        }
        guard case .awaitingCaret(let pending) = reading.focus, pending.matchesIdentity(of: original)
        else { return reading.focus.destination }
        return await settle(pending).destination
    }

    private func recheck(_ browser: BrowserCheck, for purpose: Purpose) async -> FocusResult<AXUIElement> {
        let notifications = BrowserNotifications()
        defer { notifications.stop() }
        let result = await resolve(browser, notifications: notifications, for: purpose)
        if case .secure = result { return result }
        if case .unverifiedSecureInput = result { return result }
        guard !browser.secureInput() else { return .unverifiedSecureInput(.signalChanged) }
        guard !Task.isCancelled else { return .unavailable(.changed) }
        guard browser.isCurrent() else { return switchedWindow(for: purpose) }
        guard case .found(let editor) = result else { return result }
        guard !notifications.changed else { return .unavailable(.changed) }
        if case .recording(let initial) = purpose, inputCounts() != initial { return .unavailable(.changed) }
        if case .delivery = purpose, let field = notifications.field, field != editor.element {
            return .unavailable(.changed)
        }
        return result
    }

    private func switchedWindow(for purpose: Purpose) -> FocusResult<AXUIElement> {
        guard case .recording = purpose else { return .unavailable(.changed) }
        // A new window can veto microphone start, but it can never claim this recording.
        let current = foreground()
        switch current {
        case .secure, .unverifiedSecureInput: return current
        case .found(let editor) where editor.secureInputActive: return .unverifiedSecureInput(.signalChanged)
        default: return .unavailable(.changed)
        }
    }

    private func resolve(
        _ browser: BrowserCheck, notifications: BrowserNotifications, for purpose: Purpose
    ) async -> FocusResult<AXUIElement> {
        guard !Task.isCancelled, browser.isCurrent() else { return .unavailable(.changed) }
        guard !browser.secureInput() else { return .unverifiedSecureInput(.signalChanged) }
        if let issue = await browser.wait(notifications) { return .unavailable(issue) }
        guard !browser.secureInput() else { return .unverifiedSecureInput(.signalChanged) }
        guard !Task.isCancelled, browser.isCurrent() else { return .unavailable(.changed) }
        let current = checkForeground()
        if case .diagnostic = purpose, case .unavailable(.focus) = current.focus, let next = current.browser {
            guard browser.pid == next.pid, browser.window == next.window else { return .unavailable(.changed) }
            return .unavailable(.browser)
        }
        guard let editor = current.focus.identified else { return current.focus }
        guard !editor.secureInputActive else { return .unverifiedSecureInput(.signalChanged) }
        guard !notifications.changed, browser.contains(editor), browser.isCurrent()
        else { return .unavailable(.changed) }
        return await confirm(current.focus, editor: editor, announced: notifications.field, for: purpose)
    }

    private func confirm(
        _ focus: FocusResult<AXUIElement>, editor: FocusedEditor<AXUIElement>, announced: AXUIElement?,
        for purpose: Purpose
    ) async -> FocusResult<AXUIElement> {
        switch purpose {
        case .diagnostic: break
        case .delivery(let original):
            guard editor.matchesIdentity(of: original) else { return .unavailable(.changed) }
        case .recording(let initial):
            guard let announced else { return .unavailable(.focus) }
            guard announced == editor.element, inputCounts() == initial else { return .unavailable(.changed) }
            guard editor.webText, !editor.state.customEditor, FieldState.textRole(editor.state.role)
            else { return .unavailable(.focus) }
            guard editor.state.rangeOmitted || editor.state.selection?.length == 0
            else { return .unavailable(.selection) }
            return await settle(editor)
        }
        guard case .awaitingCaret = focus else { return focus }
        return await settle(editor)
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
        // A late field must keep its first reported caret. Never replace a newly selected span.
        guard editor.state.selection?.length == 0 else { return .unavailable(.selection) }
        let unchanged = pending.state == editor.state && pending.canReplaceSelection == editor.canReplaceSelection
        guard pending.state.rangeOmitted || unchanged else { return .unavailable(.changed) }
        return current
    }
}
