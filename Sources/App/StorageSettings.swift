import DictationKit
import SwiftUI

struct StorageSettings: View {
    let coordinator: DictationCoordinator
    @State private var removing: ModelID?
    private var library: ModelLibrary { coordinator.library }
    private var settings: Preferences { coordinator.preferences.value }

    var body: some View {
        let storage = library.storage
        let summary = library.needsAccess ? nil : storage
        VStack(spacing: 0) {
            SettingsHeader(title: "Storage", text: "Keep models on this Mac or a connected drive.")
            Form {
                Section("Model folder") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(library.path)
                                .textSelection(.enabled)
                                .lineLimit(2)
                                .truncationMode(.middle)
                            if summary == nil {
                                Text(library.folderStatus)
                                    .foregroundStyle(.secondary).font(.callout)
                                    .accessibilityIdentifier("storage.unavailable")
                            }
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
                        .accessibilityLabel(library.pendingDrive == nil ? "Refresh models" : "Check Drive")
                        .accessibilityIdentifier("storage.refresh")
                        .help("Refresh models")
                    }
                    .disabled(library.modifying)
                    if let summary {
                        StorageBreakdown(
                            storage: summary, location: library.storageLocation,
                            incomplete: library.incompleteInventory, downloading: library.download != nil)
                    }
                }
                Section("Open models") {
                    ForEach(ModelID.allCases) { model in modelRow(model) }
                }
                if let storage, !storage.unused.isEmpty {
                    Section("Unused downloads") {
                        ForEach(storage.unused) { partial in
                            LabeledContent(partial.model.name) {
                                Text(partial.bytes, format: .byteCount(style: .file))
                                discard(partial)
                            }
                        }
                    }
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
        HStack(spacing: 11) {
            ModelIcon(cleanup: model == .cleanup)
            VStack(alignment: .leading, spacing: 3) {
                Text(model.name).fontWeight(.medium)
                Text(modelDetail(model))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            modelActions(model)
        }
        .padding(.vertical, 3)
    }

    private func modelDetail(_ model: ModelID) -> String {
        let purpose = SpeechEngine(rawValue: model.rawValue)?.purpose ?? "Text cleanup for Clean mode"
        if let offer = library.offer(for: model), let detail = offer.savedDetail {
            return offer.action == .resume ? "Paused · \(detail)" : detail
        }
        guard let bytes = library.manager?.store.catalog.bytes(model) else { return purpose }
        return "\(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) · \(purpose)"
    }

    @ViewBuilder private func modelActions(_ model: ModelID) -> some View {
        if let download = library.download, download.model == model {
            TransferProgress(
                download: download, pauseID: "storage.pause.\(model.rawValue)", pause: library.cancelDownload
            ).frame(width: 210)
        } else if library.removing == model {
            Text("Removing…")
        } else if library.states[model] == .inaccessible {
            Text("Folder access required").font(.callout).foregroundStyle(.secondary)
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
        } else if let offer = library.offer(for: model) {
            let action = offer.action
            let command = action == .download ? "download" : "resume"
            HStack {
                Button {
                    library.install(model, preferences: settings)
                } label: {
                    Label(action.rawValue, systemImage: action.symbol)
                }
                .accessibilityLabel("\(action.rawValue) \(model.name)")
                .accessibilityIdentifier("storage.\(command).\(model.rawValue)")
                if let partial = library.paused(model) { discard(partial) }
            }
            .fixedSize()
            .disabled(library.modifying)
        } else {
            Text(library.checking ? "Checking…" : "Unavailable").font(.callout).foregroundStyle(.secondary)
        }
    }

    private func discard(_ partial: PartialDownload) -> some View {
        DiscardDownload(partial: partial) { library.discard(partial, preferences: settings) }
            .disabled(library.modifying || !library.connected)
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

private struct DiscardDownload: View {
    let partial: PartialDownload
    let discard: () -> Void
    @State private var confirming = false

    var body: some View {
        Button("Discard…") { confirming = true }
            .accessibilityIdentifier("storage.discard.\(partial.model.rawValue)")
            .accessibilityLabel("Discard unfinished download of \(partial.model.name)")
            .confirmationDialog(
                "Discard the unfinished download of \(partial.model.name)?",
                isPresented: $confirming, titleVisibility: .visible
            ) {
                Button("Discard Download", role: .destructive, action: discard)
                Button("Keep Download", role: .cancel) {}
            } message: {
                Text("This permanently removes the unfinished files. Installed models stay in place.")
            }
    }
}
