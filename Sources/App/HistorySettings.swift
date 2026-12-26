import DictationKit
import SwiftUI

extension HistoryRetention {
    var title: String {
        switch self {
        case .hour: "1 hour"
        case .day: "1 day"
        case .week: "7 days"
        }
    }
}

struct HistorySettings: View {
    let coordinator: DictationCoordinator
    @State private var period = HistoryRetention.day
    @State private var query = ""
    @State private var confirmation: HistoryConfirmation?
    @State private var copied: UUID?
    private var history: DictationHistory { coordinator.history }

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(title: "History", text: detail)
            if let failure = history.failure {
                recovery(failure)
            } else if let archive = history.archive {
                browser(archive)
            } else if history.updating {
                ProgressView("Opening History…").frame(maxHeight: .infinity)
            } else {
                optIn
            }
            if let confirmation { prompt(confirmation) }
        }
        .onAppear { history.checkExpiry() }
        .onChange(of: history.archive == nil) { _, _ in
            query = ""
            copied = nil
            confirmation = nil
            period = .day
        }
        .task(id: copied) {
            guard copied != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            if !Task.isCancelled { copied = nil }
        }
    }

    private var detail: String {
        if history.failure != nil { return "Saving stopped. You can still dictate and copy text." }
        guard let archive = history.archive else { return "Find a phrase again after you close a draft." }
        if archive.paused { return "Saving paused. You can still copy saved phrases until they expire." }
        return "Saving up to 100 phrases on this Mac. New phrases expire after \(archive.retention.title)."
    }

    private var optIn: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                WaveformIllustration().frame(height: 44).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 7) {
                    Text("Save dictations on this Mac?")
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                    Text(
                        "History is off. Turn it on to save up to 100 phrases after the app confirms "
                            + "an insertion or you copy pending text.")
                }
                VStack(alignment: .leading, spacing: 12) {
                    Label("Text is encrypted here. Audio and Practice stay out of History.", systemImage: "lock")
                    Label(
                        "Pause anytime. Turning History off deletes all saved phrases.", systemImage: "pause.circle"
                    )
                }
                .fixedSize(horizontal: false, vertical: true)
                Divider()
                Picker("Keep phrases for", selection: $period) {
                    periods
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("history.period")
                Button("Turn On History") { history.enable(period) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("history.enable")
            }
            .frame(maxWidth: 480, alignment: .leading)
            .padding(.horizontal, 27)
            .padding(.vertical, 35)
            .frame(maxWidth: .infinity)
        }
    }

    private var periods: some View {
        ForEach(HistoryRetention.allCases, id: \.self) { option in
            Text(option.title).tag(option)
        }
    }

    private func browser(_ archive: HistoryArchive) -> some View {
        VStack(spacing: 12) {
            HStack {
                HistorySearch(query: $query)
                Button(archive.paused ? "Resume Saving" : "Pause Saving") { history.pause(!archive.paused) }
                    .disabled(history.updating)
                    .accessibilityIdentifier("history.pause")
            }
            if let notice = history.notice {
                Label(notice, systemImage: "exclamationmark.circle").font(.callout)
            }
            TimelineView(.everyMinute) { _ in
                let date = history.referenceDate
                let matches = archive.matching(query, at: date)
                if matches.isEmpty {
                    emptyResults(archive)
                } else {
                    phraseList(matches, at: date)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.background, in: RoundedRectangle(cornerRadius: 10))
            if confirmation == nil {
                controls(archive)
                    .disabled(history.updating)
            }
        }
        .disabled(confirmation != nil)
        .padding(.horizontal, 25)
        .padding(.vertical, 17)
    }

    private func phraseList(_ matches: [HistoryEntry], at date: Date) -> some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(matches) { entry in
                    HistoryRow(entry: entry, referenceDate: date, query: query, copied: copied == entry.id) {
                        copied = coordinator.copyHistory(entry.id) ? entry.id : nil
                    } remove: {
                        confirmation = .delete(entry.id)
                    }
                    .disabled(history.updating)
                    if entry.id != matches.last?.id { Divider() }
                }
            }
            .padding(.horizontal, 15)
        }
    }

    private func controls(_ archive: HistoryArchive) -> some View {
        HStack {
            Picker(
                "Keep for",
                selection: Binding(
                    get: { archive.retention },
                    set: { next in
                        if next.interval < archive.retention.interval && !archive.entries.isEmpty {
                            confirmation = .shorten(next)
                        } else {
                            history.retain(next)
                        }
                    })
            ) { periods }
            .pickerStyle(.segmented)
            .fixedSize()
            .accessibilityIdentifier("history.retention")
            Spacer()
            Button("Clear All…") { confirmation = .clear }
                .disabled(archive.entries.isEmpty)
                .accessibilityIdentifier("history.clear")
            Button("Turn Off…") { confirmation = .disable }
                .accessibilityIdentifier("history.disable")
        }
    }

    private func emptyResults(_ archive: HistoryArchive) -> some View {
        let searching = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(spacing: 9) {
            Image(systemName: searching ? "magnifyingglass" : "clock.arrow.circlepath")
                .font(.largeTitle)
                .foregroundStyle(.primary.opacity(0.72))
                .accessibilityHidden(true)
            Text(searching ? "No matching phrases" : "No saved phrases").font(.headline)
            Group {
                if searching {
                    Text("Try a shorter search or clear the search field.")
                } else if archive.paused {
                    Text("Resume saving to keep your next dictation.")
                } else {
                    Text("Dictate into an editor or copy pending text to save your first phrase.")
                }
            }
            .foregroundStyle(.primary.opacity(0.72))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 330)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(searching ? "history.noMatches" : "history.empty")
    }

    private func recovery(_ failure: HistoryFailure) -> some View {
        VStack(spacing: 15) {
            Label("History unavailable", systemImage: "lock.trianglebadge.exclamationmark")
                .font(.headline)
            Text(failure.localizedDescription).multilineTextAlignment(.center)
            HStack {
                Button(failure == .keyRemoval ? "Retry Key Removal" : "Try Again") { history.retry() }
                    .accessibilityIdentifier("history.retry")
                if failure != .inUse && failure != .keyRemoval {
                    Button("Turn Off…") { confirmation = .disable }
                        .accessibilityIdentifier("history.disable")
                }
            }
        }
        .frame(maxWidth: 400, maxHeight: .infinity)
        .disabled(history.updating || confirmation != nil)
        .padding(25)
    }

    private func prompt(_ action: HistoryConfirmation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Text(action.question).fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("This can’t be undone.").foregroundStyle(.primary.opacity(0.72))
                Spacer()
                Button("Cancel") { confirmation = nil }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("history.cancel")
                Button(action.label, role: .destructive) {
                    switch action {
                    case .clear: history.clear()
                    case .disable: history.disable()
                    case .delete(let id): history.delete(id)
                    case .shorten(let next): history.retain(next)
                    }
                    confirmation = nil
                    copied = nil
                    query = ""
                }
                .disabled(history.updating)
                .accessibilityIdentifier("history.confirm")
            }
        }
        .padding(.horizontal, 25)
        .padding(.bottom, 18)
    }
}

private enum HistoryConfirmation {
    case delete(UUID)
    case clear, disable
    case shorten(HistoryRetention)

    var question: String {
        switch self {
        case .delete: "Delete this phrase from History?"
        case .clear: "Delete all saved phrases, including any hidden by search? History will stay on."
        case .disable: "Turn off History and delete all saved phrases on this Mac?"
        case .shorten(let period): "Keep phrases for \(period.title) and delete any older ones now?"
        }
    }

    var label: String {
        switch self {
        case .delete: "Delete Phrase"
        case .clear: "Clear All"
        case .disable: "Turn Off and Delete"
        case .shorten: "Shorten Retention"
        }
    }
}
