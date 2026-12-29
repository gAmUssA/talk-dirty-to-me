import AppKit
import Combine
import DictationKit
import SwiftUI

enum SettingsPage: String, CaseIterable, Identifiable {
    case setup = "Setup Guide"
    case overview = "Overview"
    case dictation = "Dictation"
    case history = "History"
    case profiles = "Profiles"
    case vocabulary = "Vocabulary"
    case models = "AI Models"
    case storage = "Storage"
    case privacy = "Privacy"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .setup: "sparkles"
        case .overview: "waveform"
        case .dictation: "keyboard"
        case .history: "clock.arrow.circlepath"
        case .profiles: "slider.horizontal.3"
        case .vocabulary: "text.book.closed"
        case .models: "cpu"
        case .storage: "externaldrive"
        case .privacy: "hand.raised"
        }
    }
}

struct SettingsView: View {
    let coordinator: DictationCoordinator
    @Bindable var navigation: SettingsNavigation
    var volumeEvents = NSWorkspace.shared.notificationCenter
    @FocusState private var focusedPage: SettingsPage?
    private var preferences: PreferencesController { coordinator.preferences }
    private var library: ModelLibrary { coordinator.library }
    private var locked: Bool { coordinator.busy || library.modifying }

    var body: some View {
        @Bindable var reports = coordinator.reports
        HStack(spacing: 0) {
            if navigation.page != .setup {
                sidebar
                Divider()
            }
            VStack(spacing: 0) {
                if let issue = preferences.issue ?? library.issue {
                    issueBanner(issue)
                } else if showsTransfer {
                    ActiveTransfer(library: library, pauseID: "settings.pauseDownload")
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(.red.opacity(0.06))
                } else if let installed = library.recentInstall, !navigation.comparingModels {
                    InstallationNotice(model: installed, dismiss: library.dismissInstallation) {
                        if installed == .cleanup {
                            if navigation.page == .setup {
                                navigation.inspect(.models)
                            } else {
                                navigation.page = .models
                            }
                        } else {
                            navigation.comparingModels = true
                        }
                    }
                }
                if navigation.returnToGuide && navigation.page != .setup {
                    Button {
                        navigation.openGuide()
                    } label: {
                        Label("Return to Setup Guide", systemImage: "arrow.left")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 24)
                    .padding(.top, 16)
                }
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .id(navigation.page)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(minWidth: 725, minHeight: 550)
        .onAppear { coordinator.refresh() }
        .onReceive(
            volumeEvents.publisher(for: NSWorkspace.didMountNotification)
                .merge(with: volumeEvents.publisher(for: NSWorkspace.didUnmountNotification))
        ) { event in
            guard let volume = event.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL,
                library.tracksVolume(volume)
            else { return }
            coordinator.refresh()
        }
        .sheet(isPresented: $navigation.comparingModels) {
            SpeechModelChooser(coordinator: coordinator, navigation: navigation)
        }
        .sheet(isPresented: $reports.isPresented) {
            DictationReportView(coordinator: coordinator)
        }
        .task(id: library.recentInstall) {
            guard let installed = library.recentInstall else { return }
            do {
                try await Task.sleep(for: .seconds(8))
            } catch is CancellationError {
                return
            } catch {
                library.dismissInstallation()
                return
            }
            if !Task.isCancelled && library.recentInstall == installed { library.dismissInstallation() }
        }
    }

    private var showsTransfer: Bool {
        guard !navigation.comparingModels, navigation.page != .storage else { return false }
        if navigation.page == .setup && navigation.step == .speech { return false }
        return library.download != nil || library.appleTransfer != nil
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 42, height: 42)
                    .accessibilityHidden(true)
                Text("Talk Dirty\nto Me")
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .lineSpacing(-2)
            }
            .padding(.leading, 14)
            .padding(.vertical, 21)
            VStack(spacing: 3) {
                ForEach(SettingsPage.allCases.filter { $0 != .setup }) { page in navigationButton(page) }
            }
            .padding(.horizontal, 10)
            // Menu and setup links bypass the buttons and need focus after the new page mounts.
            .task(id: navigation.page) {
                if focusedPage != nil || NSApp.isFullKeyboardAccessEnabled {
                    focusedPage = navigation.page
                }
            }
            Spacer()
            Divider().padding(.horizontal, 16)
            VStack(alignment: .leading, spacing: 5) {
                StatusLabel(title: statusText, ready: library.ready(preferences.value.speech))
                Text(preferences.value.speech.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(18)
        }
        .frame(width: 183)
        .background(.regularMaterial)
    }

    private func navigationButton(_ page: SettingsPage) -> some View {
        let selected = navigation.page == page
        return Button {
            navigation.page = page
            // Reselecting the same page must also bring focus back from another row.
            focusedPage = page
        } label: {
            HStack(spacing: 8) {
                Image(systemName: page.symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                    .frame(width: 20)
                Text(page.rawValue).fontWeight(selected ? .semibold : .regular)
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .background(
                selected ? Color.accentColor.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 9)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focused($focusedPage, equals: page)
        .focusEffectDisabled(selected)
        .accessibilityIdentifier("sidebar.\(page.id)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var statusText: String {
        if coordinator.busy { return coordinator.phase.rawValue.capitalized }
        if library.checking { return "Checking…" }
        if library.warming { return "Loading model…" }
        return library.ready(preferences.value.speech) ? "Model ready" : "Check models"
    }

    @ViewBuilder private var page: some View {
        switch navigation.page {
        case .setup:
            SetupGuide(coordinator: coordinator, navigation: navigation)
        case .overview:
            OverviewView(coordinator: coordinator, navigation: navigation).disabled(locked)
        case .dictation:
            DictationSettings(preferences: preferences).disabled(locked)
        case .history:
            HistorySettings(coordinator: coordinator).id(navigation.windowSession)
        case .profiles:
            ProfileSettings(coordinator: coordinator, navigation: navigation)
                .id(navigation.windowSession)
                .disabled(locked || preferences.needsReset)
        case .vocabulary:
            VocabularySettings(preferences: preferences)
                .id(navigation.windowSession)
                .disabled(locked || preferences.needsReset)
        case .models:
            EngineSettings(preferences: preferences, library: library, navigation: navigation).disabled(locked)
        case .storage:
            StorageSettings(coordinator: coordinator).disabled(coordinator.busy)
        case .privacy:
            PrivacySettings(preferences: preferences, showHistory: { navigation.page = .history })
                .disabled(locked)
        }
    }

    private func issueBanner(_ issue: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(issue).lineLimit(3).help(issue).frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            if preferences.needsReset {
                Button("Reset Settings") { preferences.reset() }.disabled(locked)
            } else {
                Button {
                    if preferences.issue != nil { preferences.issue = nil } else { library.issue = nil }
                } label: {
                    Image(systemName: "xmark")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(14)
        .background(.orange.opacity(0.12))
    }
}

struct StatusLabel: View {
    let title: String
    let ready: Bool
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: ready ? "checkmark.circle.fill" : "info.circle")
                .foregroundStyle(ready ? Color.green : Color.secondary)
                .accessibilityHidden(true)
            Text(title)
        }
        .font(.callout)
        .accessibilityElement(children: .combine)
    }
}

struct SettingsHeader: View {
    let title: String
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.title.weight(.bold)).accessibilityAddTraits(.isHeader)
            Text(text).foregroundStyle(.primary.opacity(0.72)).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 25)
        .padding(.horizontal, 25)
    }
}
