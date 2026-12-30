import AppKit
import DictationKit
import Observation

@MainActor @Observable
final class DictationCoordinator {
    let preferences: PreferencesController
    let library: ModelLibrary
    let last: LastDictation
    let reports = LastDictationReport()
    let history: DictationHistory
    let feedback = Feedback()
    private let shortcut = GlobalShortcut()
    private let microphone = Microphone()
    let insertion: TextInsertionService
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
    var recordingLanguage: RecordingLanguage? { session.recordingLanguage }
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
}

extension DictationCoordinator {
    func chooseLanguage(_ language: SpeechLanguage, for request: UUID) {
        guard session.chooseLanguage(language, request: request) else { return }
        feedback.announceInput?("\(language.name) for this recording.")
    }

    func handle(_ action: KeyAction) {
        switch action {
        case .begin: begin()
        case .finish: finish()
        case .toggle:
            if busy { finish() } else { begin() }
        case .cancel: discard()
        }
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
        if step != nil && (!practice || practiceRequirement != nil) { return }
        prepareRecording(practice: practice)
    }

    private func prepareRecording(practice: Bool) {
        session.cancel()
        if !practice { reports.clear() }
        guard !library.modifying else {
            feedback.present(.message("Wait for the model transfer to finish."))
            return
        }
        let settings = preferences.value
        if practice || !settings.usesAppProfiles, let issue = library.recordingIssue(for: settings.speech) {
            feedback.present(.message(issue))
            return
        }
        guard
            let request = session.begin(settings, practice: practice, keyboard: { KeyboardInput.currentLanguage() })
        else { return }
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
        if !practice, session.preferences.usesAppProfiles {
            guard session.resolveProfile(for: destination.profileBundleID, request: request) else { return }
        }
        let settings = session.preferences
        let accepted = output.start(request, practice: practice, history: history) { destination }
        guard accepted, let target = output.recordingTarget(allowPaste: settings.autoPaste) else {
            let blocked = destination.recordingBlock
            let message = blocked?.message ?? "Couldn’t start dictation. Finish the previous recording and retry."
            complete(request, .message(message))
            return
        }
        if !practice { reports.begin(request, field: destination.field, model: settings.speech) }
        startRecording(request, target: target, destination: destination)
    }

    private func startRecording(
        _ request: UUID, target: RecordingTarget, destination: TextInsertionService.Destination
    ) {
        task = Task {
            guard session.request == request, !Task.isCancelled else { return }
            let settings = session.preferences
            let assigned = session.assignedProfile
            if let assigned { await library.refreshForProfile(assigned.speech) }
            guard session.request == request, !Task.isCancelled else { return }
            if let issue = library.recordingIssue(for: settings.speech, assigned: assigned != nil) {
                complete(request, .message(issue))
                return
            }
            let authorized = await Microphone.authorize()
            guard session.request == request, !Task.isCancelled else { return }
            guard authorized else {
                preferences.refresh()
                complete(request, .message("Allow microphone access in Privacy & Security to dictate."))
                return
            }
            if assigned != nil {
                let confirmed = await insertion.confirmsAssignedEditor(destination)
                guard session.request == request, !Task.isCancelled else { return }
                guard confirmed else {
                    complete(
                        request, .message("Couldn’t confirm the assigned editor. Check the cursor and try again."))
                    return
                }
            }
            openMicrophone(request, target: target)
        }
    }

    private func openMicrophone(_ request: UUID, target: RecordingTarget) {
        let settings = session.preferences
        do {
            try microphone.start(device: settings.microphone, channelFor: settings.channel(for:))
            guard session.ready(request), phase == .recording else {
                _ = microphone.stop()
                complete(request, .hidden)
                return
            }
            feedback.beginRecording(target, profile: session.assignedProfile?.name)
            if settings.sounds { NSSound(named: "Tink")?.play() }
            startMeter(request)
            library.prepareForRecording(session)
        } catch {
            complete(request, .message(error.localizedDescription))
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
        let started = ContinuousClock.now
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
                await deliver(transcript, request: request, elapsed: started.duration(to: .now))
            } catch is CancellationError {
                complete(request, .hidden)
            } catch {
                guard session.request == request, !Task.isCancelled else { return }
                reports.failed(request, elapsed: started.duration(to: .now), problem: error as? DictationError)
                complete(request, .message(error.localizedDescription))
            }
        }
    }

    private func deliver(_ result: Transcript, request: UUID, elapsed: Duration) async {
        guard session.request == request, phase == .processing else { return }
        let allowsVocabulary = session.preferences.allowsVocabulary
        guard let destination = output.receive(result, for: request, allowsVocabulary: allowsVocabulary) else {
            complete(request, .hidden)
            return
        }
        let consent = session.preferences.copyLast == nil ? nil : last.consent
        let receipt = output.historyReceipt
        let terminalPane = destination.isTerminalPane
        let delivery = await insertion.deliverWithReceipt(
            result.text, to: destination, allowPaste: session.preferences.autoPaste
        ) { [weak self] review in
            guard let self, session.lastFinished == request else { return }
            reports.review(request, verification: review.verification, restorationFailed: review.restorationFailed)
            review.forward(
                confirmed: { [self] in
                    last.remember(result.text, consent: consent)
                    receipt?.confirm(result.text)
                },
                report: { issue in
                    if case .clipboard(let message) = issue { preferences.issue = message }
                    let display = output.reviewPaste(
                        result, issue: issue, terminalPane: terminalPane, consent: consent, receipt: receipt)
                    if let display { feedback.present(display) }
                })
        }
        guard session.request == request, !Task.isCancelled else { return }
        reports.finish(request, elapsed: elapsed, direct: delivery.attemptedDirect, delivery: delivery.outcome)
        if delivery.outcome == .blockedAndRestoreFailed {
            preferences.issue = ClipboardFailure.restore.localizedDescription
            return complete(request, .message("Dictation discarded. The previous clipboard could not be restored."))
        }
        let outcome = delivery.result
        if outcome == .inserted { last.remember(result.text, consent: consent) }
        complete(request, output.feedback(for: result, outcome: outcome, consent: consent))
        if canCopy { preferences.refreshInsertion() }
    }

    private func complete(_ request: UUID, _ display: Feedback.Display) {
        guard session.end(request) else { return }
        reports.abandon(request)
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

    func copy() {
        guard canCopy, !insertion.pasteInFlight else { return }
        do {
            guard let copied = try output.copyPending(using: insertion.copy) else { return }
            last.remember(copied.text, consent: copied.consent)
            feedback.present(.message("Copied to this Mac’s clipboard."))
        } catch { feedback.present(.copy(error.localizedDescription)) }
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
        reports.abandon(request)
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
        reports.clear()
        output.clearSample()
        output.discardPending()
        last.setEnabled(false)
        library.close()
        try insertion.restore()
        try shortcut.close()
    }
}
