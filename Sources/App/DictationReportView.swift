import SwiftUI

extension DictationReport {
    var symbol: String {
        switch outcome {
        case .inserted, .pasted: "checkmark.circle.fill"
        case .waiting: "clock"
        case .copy: "doc.on.doc"
        case .checkPaste, .unconfirmedPaste: "text.cursor"
        case .processing: "exclamationmark.triangle"
        }
    }

    fileprivate var color: Color {
        if restorationFailed { return .orange }
        return switch outcome {
        case .inserted, .pasted: .green
        case .waiting: .secondary
        case .copy, .checkPaste, .unconfirmedPaste, .processing: .orange
        }
    }
}

struct DictationReportView: View {
    let coordinator: DictationCoordinator
    private var reports: LastDictationReport { coordinator.reports }

    var body: some View {
        if let report = reports.current {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Last Dictation Report")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text(EditorReport.header()).font(.callout).foregroundStyle(GuideColor.detail)
                }
                summary(report)
                VStack(alignment: .leading, spacing: 5) {
                    Text(
                        "No dictated text or app names. This report clears on your next dictation or when you quit."
                    )
                    Text(copyNotice)
                        .accessibilityIdentifier("report.notice")
                }
                .font(.callout)
                .foregroundStyle(GuideColor.detail)
                .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Clear Report", role: .destructive) { reports.clear(report.id) }
                        .accessibilityIdentifier("report.clear")
                    Spacer()
                    Button("Copy Report") { coordinator.copyDictationReport(report.id) }
                        .accessibilityIdentifier("report.copy")
                        .disabled(report.outcome == .waiting || !coordinator.canCheckEditor)
                    Button("Done") { reports.isPresented = false }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("report.done")
                }
            }
            .padding(24)
            .frame(width: 486, alignment: .leading)
            .background(Color(nsColor: .windowBackgroundColor))
            .onExitCommand { reports.isPresented = false }
        }
    }

    private func summary(_ report: DictationReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(report.title).font(.headline)
            } icon: {
                Image(systemName: report.symbol).foregroundStyle(report.color)
            }
            .accessibilityIdentifier("report.outcome")
            Divider()
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 10) {
                ForEach(report.facts, id: \.label) { fact in
                    GridRow(alignment: .firstTextBaseline) {
                        Text(fact.label).foregroundStyle(GuideColor.detail).fixedSize()
                        Text(fact.value).monospacedDigit().fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.15)))
    }

    private var copyNotice: String {
        switch reports.copyState {
        case .ready: "Copy Report replaces this Mac’s clipboard."
        case .copied: "Report copied to this Mac’s clipboard."
        case .failed: "Couldn’t copy the report. Try again."
        }
    }
}
