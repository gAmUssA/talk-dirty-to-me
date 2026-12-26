import DictationKit
import SwiftUI

struct ModelStorage {
    enum Category: String, CaseIterable, Identifiable {
        case speech = "Speech models"
        case cleanup = "Text cleanup"
        case paused = "Paused downloads"
        case unused = "Unused downloads"

        var id: String { rawValue }
        var color: Color {
            switch self {
            case .speech: .red
            case .cleanup: .purple
            case .paused: .orange
            case .unused: .gray
            }
        }
    }

    private var bytes: [Category: Int64] = [:]
    private(set) var unused: [PartialDownload] = []
    var total: Int64 { bytes.values.reduce(0, +) }

    init(catalog: ModelCatalog, installed: Set<ModelID>, downloads: [PartialDownload], active: ModelID?) {
        for model in installed {
            bytes[model == .cleanup ? .cleanup : .speech, default: 0] += catalog.bytes(model)
        }
        for partial in downloads {
            if !partial.current || installed.contains(partial.model) {
                unused.append(partial)
                bytes[.unused, default: 0] += partial.bytes
            } else if partial.model != active {
                bytes[.paused, default: 0] += partial.bytes
            }
        }
    }

    subscript(_ category: Category) -> Int64 { bytes[category, default: 0] }
}

extension ModelLibrary {
    func tracksVolume(_ volume: URL) -> Bool {
        guard pendingDrive == nil, volume.isFileURL, let root = manager?.store.root else { return false }
        let path = volume.pathComponents
        return path.count > 1 && root.pathComponents.starts(with: path)
    }

    var storage: ModelStorage? {
        guard let manager, connected, !checking, pendingDrive == nil else { return nil }
        return ModelStorage(
            catalog: manager.store.catalog, installed: installed, downloads: downloads, active: transferring)
    }

    var folderStatus: String {
        if pendingDrive != nil { return "Check drive to see installed models" }
        if checking { return "Checking…" }
        if needsAccess { return "Folder access required" }
        return "Folder unavailable"
    }

    var storageLocation: String {
        let path = manager?.store.root.pathComponents ?? []
        if path.starts(with: ["/", "Volumes"]), path.count > 2 { return "on \(path[2])" }
        return "in this folder"
    }
}

struct StorageBreakdown: View {
    let storage: ModelStorage
    let location: String
    let incomplete: Bool
    let downloading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if storage.total > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(storage.total, format: .byteCount(style: .file))
                        .font(.title2.weight(.bold))
                        .fixedSize()
                        .accessibilityIdentifier("storage.total")
                    Text(location).foregroundStyle(.secondary)
                }
                meter
                Grid(horizontalSpacing: 22, verticalSpacing: 7) {
                    GridRow {
                        legend(.speech)
                        legend(.cleanup)
                    }
                    GridRow {
                        legend(.paused)
                        legend(.unused)
                    }
                }
            } else if !incomplete && !downloading {
                Text("No models downloaded yet").foregroundStyle(.secondary)
                    .accessibilityIdentifier("storage.empty")
            }
            if incomplete {
                Label("Some files couldn’t be counted. Check the model folder.", systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("storage.incomplete")
            }
            if downloading {
                Text("Totals exclude the current download.").foregroundStyle(.secondary)
            }
        }
        .font(.callout)
        .padding(.vertical, 3)
    }

    private var meter: some View {
        let parts = ModelStorage.Category.allCases.filter { storage[$0] > 0 }
        return GeometryReader { bounds in
            let available = max(0, bounds.size.width - CGFloat(parts.count - 1) * 2)
            HStack(spacing: 2) {
                ForEach(parts) { part in
                    let ratio = CGFloat(storage[part]) / CGFloat(storage.total)
                    Capsule().fill(part.color).frame(width: available * ratio)
                }
            }
        }
        .frame(height: 9)
        .accessibilityHidden(true)
    }

    private func legend(_ category: ModelStorage.Category) -> some View {
        let bytes = storage[category]
        return HStack(spacing: 6) {
            Circle().fill(category.color).frame(width: 8, height: 8)
            Text(category.rawValue).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 1)
            Text(bytes == 0 ? "0 B" : bytes.formatted(.byteCount(style: .file)))
                .monospacedDigit().foregroundStyle(.secondary).fixedSize()
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("storage.bytes.\(category.rawValue)")
    }
}
