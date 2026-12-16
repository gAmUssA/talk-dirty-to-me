import DictationKit
import SwiftUI

struct EditorCheckView: View {
    let review: EditorReview
    let coordinator: DictationCoordinator
    let openPrivacy: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var indicator: (symbol: String, color: Color) {
        switch review.diagnostic {
        case .ready(_, .insert, _, _): ("text.cursor", .green)
        case .ready(_, .paste, _, _): ("clipboard", .green)
        case .ready(_, .copy, _, _), .unavailable: ("doc.on.doc", .orange)
        case .protectedField, .unverified: ("lock.fill", .red)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            summary
            if review.expanded { preview }
            actions
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            if reduceTransparency {
                shape.fill(Color(nsColor: .windowBackgroundColor))
            } else {
                shape.fill(.regularMaterial)
            }
            shape.strokeBorder(.primary.opacity(0.12))
        }
        .task(id: review.needsAccess) {
            if review.needsAccess { await coordinator.preferences.waitForInsertionAccess() }
        }
    }

    private var summary: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: indicator.symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(indicator.color)
                .frame(width: 36, height: 36)
                .background(indicator.color.opacity(0.14), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                if let editor = review.localEditor {
                    Text(verbatim: editor)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Text(review.title).font(.headline)
                Text(review.guidance).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                coordinator.feedback.dismissEditor(review.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .frame(width: 26, height: 26)
                    .background(.secondary.opacity(0.13), in: Circle())
            }
            .buttonStyle(.plain)
            .help("Dismiss editor check")
            .accessibilityLabel("Dismiss editor check")
            .accessibilityIdentifier("editor.dismiss")
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: review.report)
                .font(.system(.callout, design: .monospaced))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityIdentifier("editor.preview")
            HStack {
                Text(review.copyNotice)
                    .font(.callout)
                    .foregroundStyle(review.copyState == .failed ? Color.red : .secondary)
                    .accessibilityIdentifier("editor.copyStatus")
                Spacer()
                Button("Copy Report") { coordinator.copyEditorReport(review.id) }
                    .buttonStyle(.borderedProminent)
                    .disabled(!coordinator.canCheckEditor)
                    .accessibilityIdentifier("editor.copy")
            }
        }
    }

    private var actions: some View {
        HStack {
            Button(review.expanded ? "Hide Report" : "Review Report") {
                coordinator.feedback.toggleReport(review.id)
            }
            .accessibilityIdentifier("editor.review")
            Spacer()
            if review.offersPrivacy {
                Button("Privacy…", action: openPrivacy)
                    .accessibilityIdentifier("editor.privacy")
            }
            Button("Check Again") { coordinator.checkEditor() }
                .accessibilityIdentifier("editor.recheck")
        }
        .disabled(!coordinator.canCheckEditor)
    }
}
