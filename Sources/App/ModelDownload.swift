import DictationKit
import SwiftUI

// Callbacks capture one attempt. A late update cannot affect a different download of the same model.
@Observable @MainActor
final class ModelDownload {
    let model: ModelID
    private(set) var progress: Double
    private(set) var verifying = false

    init(_ model: ModelID, saved: Int64, total: Int64) {
        self.model = model
        progress = min(0.999, Double(saved) / Double(total))
    }

    func advance(_ value: Double) {
        progress = max(progress, value)
    }

    func verify() {
        verifying = true
    }

    var caption: String {
        if progress == 1 { return "Finishing…" }
        if verifying { return "Verifying…" }
        if progress == 0 { return "Connecting…" }
        return progress.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .down))
    }
}

struct DownloadOffer: Equatable {
    enum Action: String {
        case download = "Download"
        case resume = "Resume"
        case verify = "Verify"

        var symbol: String {
            switch self {
            case .download: "arrow.down.circle"
            case .resume: "play.circle"
            case .verify: "checkmark.shield"
            }
        }
    }

    let total: Int64
    let saved: Int64?

    var action: Action {
        guard let saved else { return .download }
        return saved == total ? .verify : .resume
    }

    var label: String {
        guard action != .verify else { return action.rawValue }
        let remaining = ByteCountFormatter.string(fromByteCount: total - (saved ?? 0), countStyle: .file)
        return "\(action.rawValue) \(remaining)"
    }

    var savedDetail: String? {
        guard let saved else { return nil }
        let size = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
        if action == .verify { return "\(size) saved · Ready to verify" }
        let done = ByteCountFormatter.string(fromByteCount: saved, countStyle: .file)
        return "\(done) of \(size) saved"
    }
}

extension ModelLibrary {
    func offer(for model: ModelID) -> DownloadOffer? {
        guard connected, !checking, states[model] == .missing, transferring != model, let manager else {
            return nil
        }
        return DownloadOffer(total: manager.store.catalog.bytes(model), saved: paused(model)?.bytes)
    }
}

struct TransferProgress: View {
    let download: ModelDownload
    let pauseID: String
    let pause: () -> Void

    var body: some View {
        HStack(spacing: 9) {
            ProgressView(value: download.progress)
                .progressViewStyle(.linear)
                .tint(.red)
                .frame(minWidth: 48)
                .accessibilityLabel("Installing \(download.model.name)")
                .accessibilityValue(download.caption)
            Text(download.caption)
                .font(.callout.monospacedDigit())
                .fixedSize()
                .accessibilityHidden(true)
            Button("Pause", action: pause)
                .disabled(download.progress == 1)
                .accessibilityLabel("Pause download of \(download.model.name)")
                .accessibilityIdentifier(pauseID)
        }
    }
}

struct ActiveTransfer: View {
    let library: ModelLibrary
    let pauseID: String

    var body: some View {
        HStack(spacing: 12) {
            if let download = library.download {
                Text(download.model.name).fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
                TransferProgress(download: download, pauseID: pauseID, pause: library.cancelDownload)
            } else if let transfer = library.appleTransfer {
                ProgressView().controlSize(.small)
                Text("Installing \(transfer.name)…")
                Spacer()
                Button("Cancel") { library.cancelDownload() }
            }
        }
        .frame(minHeight: 26)
    }
}

struct InstallationNotice: View {
    let model: ModelID
    let dismiss: () -> Void
    let review: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).accessibilityHidden(true)
            Text("\(model.name) installed").fontWeight(.medium)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button("Review") {
                dismiss()
                review()
            }
            .accessibilityIdentifier("installation.review")
            Button(action: dismiss) {
                Image(systemName: "xmark").frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss installation notice")
            .accessibilityIdentifier("installation.dismiss")
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 18)
        .background(.green.opacity(0.09))
    }
}
