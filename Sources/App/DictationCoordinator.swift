import AppKit
import DictationKit
import Observation

@MainActor @Observable
final class DictationCoordinator {
    let preferences: PreferencesController
    let library: ModelLibrary
    let last: LastDictation
    let history: DictationHistory
    let feedback = Feedback()
    private let shortcut = GlobalShortcut()
    private let microphone = Microphone()
    private let insertion: TextInsertionService
    private var session = DictationSession()
    private(set) var output: DictationOutput
    var rehearsal = ShortcutRehearsal.waiting
    @ObservationIgnored var focusedSetup: (() -> SetupStep?)?
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var editorTask: Task<Void, Never>?
    @ObservationIgnored private var meter: Task<Void, Never>?

    init(
        preferences: PreferencesController = PreferencesController(), library: ModelLibrary = ModelLibrary(),
        output: DictationOutput = DictationOutput(), insertion: TextInsertionService = TextInsertionService(),
        history: DictationHistory = DictationHistory()
    ) {
        self.preferences = preferences
        self.library = library
        self.output = output
        self.insertion = insertion
        self.history = history
        last = LastDictation(enabled: preferences.value.copyLast != nil)
        preferences.didGrantInsertion = { [weak self] in
            guard let self else { return }
            feedback.accessGranted(pending: canCopy)
        }
        if !preferences.value.onboardingComplete { library.deferFirstVolumeCheck() }
    }

    var phase: DictationPhase { session.phase }
    var busy: Bool { phase != .idle }
    var canCopy: Bool { output.pending != nil && !busy }
    var canCheckEditor: Bool { !busy && !insertion.pasteInFlight }
    var readyForUpdate: Bool {
        !busy && !canCopy && !insertion.pasteInFlight && !library.modifying && !history.updating
            && !preferences.inputCheck.running
    }
}

extension DictationCoordinator {
    func start() {
        history.load()
        shortcut.onAction = { [weak self] action in self?.receivedShortcut(action) }
        shortcut.onCopyLast = { [weak self] in self?.copyLatest() }
        shortcut.holdToTalk = preferences.value.holdToTalk
        do {
            try shortcut.bind(preferences.value.shortcut)
        } catch {
            rehearsal = .unavailable
            preferences.issue = error.localizedDescription
        }
        do {
            try shortcut.bindCopyLast(preferences.value.copyLast)
        } catch {
            preferences.issue = "Copy Last is available in the waveform menu. " + error.localizedDescription
        }
        preferences.didChange = { [weak self] old, next in try self?.apply(old: old, next: next) }
        refresh()
    }

    private func apply(old: Preferences, next: Preferences) throws {
        var previous = old
        previous.onboardingComplete = next.onboardingComplete
        if previous == next { return }
        guard !busy, !library.modifying else { throw DictationError.busy }
        if old.shortcut != next.shortcut {
            try shortcut.bind(next.shortcut)
            rehearsal = .waiting
        }
        if old.copyLast != next.copyLast {
            try shortcut.bindCopyLast(next.copyLast)
            last.setEnabled(next.copyLast != nil)
        }
        if old.holdToTalk != next.holdToTalk { rehearsal.reset() }
        shortcut.holdToTalk = next.holdToTalk
        let textChanged = TranscriptRules.candidates(for: old) != TranscriptRules.candidates(for: next)
        if old.speech != next.speech || textChanged {
            library.prepare(next)
        }
    }

    func refresh(checkDrive: Bool = false) {
        preferences.refresh()
        Task {
            await library.refreshLocal(checkDrive: checkDrive)
            await library.refreshApple()
            if !busy && !library.modifying && !library.warming { library.prepare(preferences.value) }
        }
    }
}

extension DictationCoordinator {
    func handle(_ action: KeyAction) {
        switch action {
        case .begin: begin()
        case .finish: finish()
        case .toggle:
            if busy { finish() } else { begin() }
        case .cancel: discard()
        }
    }

    func togglePractice() {
        guard focusedSetup?() == .practice, !busy || output.practicing else { return }
        handle(.toggle)
    }

    func leavePractice() {
        rehearsal.reset()
        if output.practicing { discard() }
        output.clearSample()
    }

    func updatePracticeSpelling() {
        guard !busy else { return }
        output.updateSample(using: preferences.value)
    }

    private func begin() {
        guard !busy else { return }
        preferences.inputCheck.clear()
        editorTask?.cancel()
        guard !insertion.pasteInFlight else {
            feedback.present(.message("Finishing the previous paste. Try the shortcut again."))
            return
        }
        let step = focusedSetup?()
        let practice = step == .practice
        if let step {
            guard step == .practice, practiceRequirement == nil else { return }
        }
        session.cancel()
        guard !library.modifying else {
            feedback.present(.message("Wait for the model transfer to finish."))
            return
        }
        let settings = preferences.value
        if settings.speech.model != nil, library.pendingDrive != nil {
            feedback.present(.message("Choose Check Drive in Setup Guide → Speech to find your models."))
            return
        }
        guard library.ready(settings.speech), library.engines != nil else {
            feedback.present(.message("\(settings.speech.name) needs attention. Check Settings → Storage."))
            return
        }
        guard let request = session.begin(settings) else { return }
        let originalPID = practice ? nil : NSWorkspace.shared.frontmostApplication?.processIdentifier
        feedback.present(.preparing)
        listenForEscape(true)
        if practice { return bind(.manual, request: request, practice: true) }
        editorTask = insertion.inspectWhenReady(allowPaste: settings.autoPaste) { [weak self] inspection in
            guard let self, session.request == request else { return }
            let destination = inspection.destination.checkingApplication(
                unchanged: originalPID == NSWorkspace.shared.frontmostApplication?.processIdentifier)
            bind(destination, request: request, practice: false)
        }
    }

    private func bind(_ destination: TextInsertionService.Destination, request: UUID, practice: Bool) {
        let settings = session.preferences
        let accepted = output.start(request, practice: practice, history: history) { destination }
        guard accepted, let target = output.recordingTarget(allowPaste: settings.autoPaste) else {
            let blocked = destination.recordingBlock
            let message = blocked?.message ?? "Couldn’t start dictation. Finish the previous recording and retry."
            complete(request, .message(message))
            return
        }
        startRecording(settings, request: request, target: target)
    }

    private func startRecording(_ settings: Preferences, request: UUID, target: RecordingTarget) {
        task = Task {
            let authorized = await Microphone.authorize()
            guard session.request == request, !Task.isCancelled else { return }
            guard authorized else {
                preferences.refresh()
                complete(request, .message("Allow microphone access in Privacy & Security to dictate."))
                return
            }
            do {
                try microphone.start(device: settings.microphone, channelFor: settings.channel(for:))
                guard session.ready(request), phase == .recording else {
                    _ = microphone.stop()
                    complete(request, .hidden)
                    return
                }
                feedback.beginRecording(target)
                if settings.sounds { NSSound(named: "Tink")?.play() }
                startMeter(request)
            } catch {
                complete(request, .message(error.localizedDescription))
            }
        }
    }

    private func startMeter(_ request: UUID) {
        let started = ContinuousClock.now
        meter = Task {
            while session.request == request && phase == .recording && !Task.isCancelled {
                let seconds = Int(started.duration(to: .now).components.seconds)
                if let issue = feedback.update(microphone, elapsed: seconds) {
                    _ = microphone.stop()
                    complete(request, .message(issue))
                    return
                }
                if microphone.full || seconds >= AudioClip.maximumSeconds {
                    finish()
                    return
                }
                do {
                    try await Task.sleep(for: .milliseconds(40))
                } catch {
                    if !Task.isCancelled { discard() }
                    return
                }
            }
        }
    }

    private func finish() {
        guard let request = session.request else { return }
        if phase == .preparing {
            discard()
            return
        }
        guard session.stop() else { return }
        meter?.cancel()
        meter = nil
        guard let recording = microphone.stop(), let engines = library.engines else {
            complete(request, .message("Recording interrupted. Check your microphone and model."))
            return
        }
        let settings = session.preferences
        if settings.sounds { NSSound(named: "Pop")?.play() }
        feedback.present(.processing)
        task = Task {
            do {
                let clip = try await recording.clip()
                let transcript = try await engines.recognize(clip, settings: settings)
                try Task.checkCancellation()
                await deliver(transcript, request: request)
            } catch is CancellationError {
                complete(request, .hidden)
            } catch {
                complete(request, .message(error.localizedDescription))
            }
        }
    }

    private func deliver(_ result: Transcript, request: UUID) async {
        guard session.request == request, phase == .processing else { return }
        let allowsVocabulary = session.preferences.allowsVocabulary
        guard let destination = output.receive(result, for: request, allowsVocabulary: allowsVocabulary) else {
            complete(request, .hidden)
            return
        }
        let consent = session.preferences.copyLast == nil ? nil : last.consent
        let receipt = output.historyReceipt
        let terminalPane = destination.isTerminalPane
        let outcome = await insertion.deliverAndVerify(
            result.text, to: destination, allowPaste: session.preferences.autoPaste,
            confirmedPaste: { [weak self] in
                guard let self, session.lastFinished == request else { return }
                last.remember(result.text, consent: consent)
                receipt?.confirm(result.text)
            },
            report: { [weak self] issue in
                guard let self else { return }
                if case .clipboard(let message) = issue { preferences.issue = message }
                guard session.lastFinished == request else { return }
                let display = output.reviewPaste(
                    result, issue: issue, terminalPane: terminalPane, consent: consent, receipt: receipt)
                if let display { feedback.present(display) }
            })
        guard session.request == request, !Task.isCancelled else { return }
        if outcome == .inserted { last.remember(result.text, consent: consent) }
        let display = output.feedback(for: result, outcome: outcome, consent: consent)
        complete(request, display)
        if canCopy { preferences.refreshInsertion() }
    }

    private func complete(_ request: UUID, _ display: Feedback.Display) {
        guard session.end(request) else { return }
        meter?.cancel()
        meter = nil
        task = nil
        output.end(request, display: display)
        listenForEscape(false)
        feedback.present(display)
    }

    private func listenForEscape(_ active: Bool) {
        do { try shortcut.listenForEscape(active) } catch { preferences.issue = error.localizedDescription }
    }

    func checkEditor() {
        guard canCheckEditor else { return }
        editorTask?.cancel()
        let display = feedback.display
        let paste = preferences.value.autoPaste
        editorTask = insertion.diagnoseWhenReady(allowPaste: paste) { [weak self] result, app in
            guard let self, canCheckEditor, feedback.display == display else { return }
            feedback.present(.editor(EditorReview(result, application: app)))
            preferences.refreshInsertion()
        }
    }

    func copyEditorReport(_ id: UUID) {
        guard canCheckEditor else { return }
        feedback.copyReport(id, using: insertion.copy)
    }

    func copy() {
        guard canCopy, !insertion.pasteInFlight else { return }
        do {
            guard let copied = try output.copyPending(using: insertion.copy) else { return }
            last.remember(copied.text, consent: copied.consent)
            feedback.present(.message("Copied to this Mac’s clipboard."))
        } catch { feedback.present(.copy(error.localizedDescription)) }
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

    func discardText() {
        guard canCopy else { return }
        output.discardPending()
        feedback.present(.hidden)
    }

    func discard() {
        editorTask?.cancel()
        editorTask = nil
        guard let request = session.request else {
            feedback.present(.hidden)
            return
        }
        output.end(request, display: .hidden)
        session.cancel()
        meter?.cancel()
        task?.cancel()
        meter = nil
        task = nil
        _ = microphone.stop()
        listenForEscape(false)
        feedback.present(.hidden)
    }

    func close() throws {
        preferences.inputCheck.clear()
        discard()
        history.stop()
        output.clearSample()
        output.discardPending()
        last.setEnabled(false)
        library.close()
        try insertion.restore()
        try shortcut.close()
    }
}
