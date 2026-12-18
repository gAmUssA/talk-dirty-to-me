import DictationKit
import SwiftUI

struct StorageSettings: View {
    let coordinator: DictationCoordinator
    @State private var removing: ModelID?
    private var library: ModelLibrary { coordinator.library }
    private var settings: Preferences { coordinator.preferences.value }
    private var total: String {
        let size = library.installed.reduce(Int64.zero) { $0 + (library.manager?.store.catalog.bytes($1) ?? 0) }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    private var storageSummary: String {
        if library.pendingDrive != nil { return "Check drive to see installed models" }
        if library.checking { return "Checking…" }
        return library.connected ? "\(total) installed" : "Folder unavailable"
    }

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(title: "Storage", text: "Keep open models on this Mac or a connected drive.")
            Form {
                Section("Model folder") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(library.path)
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .truncationMode(.middle)
                            Text(library.needsAccess ? "Folder access required" : storageSummary)
                                .foregroundStyle(.secondary)
                                .font(.callout)
                        }
                        Spacer()
                        Button(library.needsAccess ? "Allow Folder…" : "Choose…") {
                            library.selectFolder(preferences: settings)
                        }
                        Button {
                            coordinator.refresh(checkDrive: true)
                        } label: {
                            if library.pendingDrive != nil {
                                Text("Check Drive…")
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .accessibilityLabel("Refresh models")
                        .help("Refresh models")
                    }
                    .disabled(library.modifying)
                }
                Section("Open models") {
                    ForEach(ModelID.allCases) { model in modelRow(model) }
                }
                Section("Managed by Apple") {
                    appleSpeech(.appleEnglish)
                    appleSpeech(.appleRussian)
                    LabeledContent("Apple Intelligence", value: library.intelligence.rawValue)
                }
            }
            .formStyle(.grouped)
        }
        .confirmationDialog(
            "Move \(removing?.name ?? "model") to the Trash?",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            titleVisibility: .visible, presenting: removing
        ) { model in
            Button("Move to Trash", role: .destructive) {
                library.remove(model, preferences: settings)
            }
            Button("Cancel", role: .cancel) { removing = nil }
        } message: { _ in
            Text("You can download this model again. Any selection that uses it will need another model.")
        }
    }

    private func modelRow(_ model: ModelID) -> some View {
        let bytes = library.manager?.store.catalog.bytes(model) ?? 0
        let size = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        let kind = model == .cleanup ? "Text" : "Speech"
        let note =
            switch model {
            case .gigaam: " · Recommended for multilingual dictation"
            case .gigaamDev: " · Russian developer prompts"
            case .gigaamDev10K: " · Russian prompts with rare package names"
            default: ""
            }
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.name)
                Text("\(kind) · \(size)\(note)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if library.transferring == model {
                ProgressView(value: library.progress).frame(width: 100)
                    .accessibilityLabel("Installing \(model.name)")
                Button("Cancel") { library.cancelDownload() }
            } else if library.removing == model {
                Text("Removing…")
            } else if library.states[model] == .inaccessible {
                Text("Folder access required").foregroundStyle(.secondary)
            } else if library.installed.contains(model) || library.states[model] == .damaged {
                let installed = library.installed.contains(model)
                StatusLabel(title: installed ? "Installed" : "Reinstall", ready: installed)
                Button {
                    removing = model
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(library.modifying)
                .accessibilityLabel("Remove \(model.name)")
                .help("Move \(model.name) to Trash")
            } else {
                Button("Download") { library.install(model, preferences: settings) }
                    .disabled(library.modifying || !library.connected)
                    .accessibilityLabel("Download \(model.name)")
                    .accessibilityIdentifier("storage.download.\(model.rawValue)")
            }
        }
    }

    private func appleSpeech(_ engine: SpeechEngine) -> some View {
        LabeledContent(engine.name) {
            if library.appleTransfer == engine {
                ProgressView().controlSize(.small)
                Button("Cancel") { library.cancelDownload() }
            } else if library.apple[engine] == .download {
                Button("Install…") { library.installApple(engine, preferences: settings) }
                    .disabled(library.modifying)
                    .accessibilityLabel("Install \(engine.name)")
            } else {
                StatusLabel(title: library.readiness(engine), ready: library.ready(engine))
            }
        }
    }
}
