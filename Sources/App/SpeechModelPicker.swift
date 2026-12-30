import DictationKit
import SwiftUI

extension SpeechEngine {
    var purpose: String {
        switch self {
        case .gigaam: "English and Russian together · 21 languages"
        case .tinyASR: "Compact model for English, Russian or Ukrainian"
        case .gigaamDev: "Russian prompts with English technical terms"
        case .gigaamDev10K: "Rare library and package names in Russian"
        case .qwen17: "Switch languages after a pause"
        case .qwen06: "Short everyday messages"
        case .parakeet: "Fast dictation with automatic language detection"
        case .whisper: "English, Russian and Ukrainian keyboards"
        case .appleEnglish: "English only · Managed by macOS"
        case .appleRussian: "Russian only · Managed by macOS"
        }
    }
}

struct SpeechModelPicker: View {
    let engine: SpeechEngine
    let navigation: SettingsNavigation

    var body: some View {
        Button {
            navigation.comparingModels = true
        } label: {
            HStack(spacing: 10) {
                ModelIcon()
                Text(engine.name).fontWeight(.semibold)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                Label("Compare…", systemImage: "chevron.up.chevron.down")
                    .foregroundStyle(Color.accentColor)
                    .fixedSize()
            }
            .frame(maxWidth: .infinity, minHeight: 34)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Compare speech models")
        .accessibilityValue(engine.name)
        .accessibilityIdentifier(navigation.page == .setup ? "setup.model" : "models.compare")
    }
}

struct ModelIcon: View {
    var cleanup = false

    var body: some View {
        let color: Color = cleanup ? .purple : .red
        Image(systemName: cleanup ? "textformat" : "waveform")
            .font(.system(.body, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: 28, height: 28)
            .background(color.opacity(0.11), in: RoundedRectangle(cornerRadius: 8))
            .accessibilityHidden(true)
    }
}

struct SpeechModelChooser: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    private var preferences: PreferencesController { coordinator.preferences }
    private var library: ModelLibrary { coordinator.library }
    private var current: SpeechEngine { preferences.value.speech }
    private var locked: Bool { coordinator.busy || library.modifying || preferences.needsReset }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Speech models").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                Text("Choose a name to switch. Downloading keeps your current selection.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
            .padding(.vertical, 15)
            Divider()
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(SpeechEngine.allCases) { engine in
                        if engine != SpeechEngine.allCases.first { Divider().padding(.leading, 33) }
                        row(engine)
                    }
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 6)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(.background)
            Divider()
            footer
        }
        .frame(width: 568, height: 548)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func row(_ engine: SpeechEngine) -> some View {
        let selected = engine == current
        let unsupported = library.apple[engine] == .unsupported
        return HStack(spacing: 8) {
            Button {
                if !selected { preferences.set(\.speech, engine) }
                if preferences.value.speech == engine { navigation.comparingModels = false }
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark")
                        .font(.headline.bold()).foregroundStyle(.red)
                        .opacity(selected ? 1 : 0)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(engine.name).fontWeight(.medium)
                        Text(detail(engine)).font(.callout).foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(engine.name)
            .accessibilityValue(detail(engine))
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("chooser.select.\(engine.id)")
            .disabled(locked || unsupported)
            accessory(engine)
        }
        .padding(.horizontal, 8)
        .frame(minHeight: 46)
        .background(selected ? Color.red.opacity(0.075) : .clear, in: RoundedRectangle(cornerRadius: 9))
    }

    private func detail(_ engine: SpeechEngine) -> String {
        guard let model = engine.model, let bytes = library.manager?.store.catalog.bytes(model) else {
            return engine.purpose
        }
        let size =
            library.offer(for: model)?.savedDetail
            ?? ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        return "\(engine.purpose) · \(size)"
    }

    @ViewBuilder private func accessory(_ engine: SpeechEngine) -> some View {
        if let model = engine.model, let download = library.download, download.model == model {
            TransferProgress(download: download, pauseID: "chooser.pause", pause: library.cancelDownload)
                .frame(width: 215)
        } else if let model = engine.model, let offer = library.offer(for: model) {
            Button(offer.action.rawValue) {
                library.install(model, preferences: preferences.value)
            }
            .accessibilityLabel("\(offer.action.rawValue) \(engine.name)")
            .accessibilityIdentifier("chooser.download.\(engine.id)")
            .disabled(locked)
        } else if library.appleTransfer == engine {
            Button("Cancel") { library.cancelDownload() }
        } else if library.apple[engine] == .download {
            Button("Install…") { library.installApple(engine, preferences: preferences.value) }
                .accessibilityLabel("Install \(engine.name) with macOS")
                .disabled(locked)
        } else {
            let ready = library.ready(engine)
            Text(ready ? "Installed" : library.readiness(engine))
                .font(.callout.weight(ready ? .medium : .regular))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 135, alignment: .trailing)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chooser.status.\(engine.id)")
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Button("Storage…") {
                navigation.comparingModels = false
                if navigation.page == .setup {
                    navigation.inspect(.storage)
                } else {
                    navigation.page = .storage
                }
            }
            .accessibilityIdentifier("chooser.storage")
            Spacer(minLength: 0)
            if let issue = preferences.issue ?? library.issue {
                Text(issue).font(.callout).lineLimit(3).help(issue)
            } else if let model = library.recentInstall {
                Label("\(model.name) installed", systemImage: "checkmark.circle.fill")
                    .font(.callout)
            }
            Button("Done") { navigation.comparingModels = false }
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("chooser.done")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 13)
    }
}
