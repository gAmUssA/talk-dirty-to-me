import DictationKit
import SwiftUI

struct HistorySearch: View {
    @Binding var query: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 7) {
            Button {
                focused = true
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .keyboardShortcut("f", modifiers: .command)
            .accessibilityLabel("Find in history")
            .accessibilityIdentifier("history.find")
            TextField("Search phrases", text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
                .autocorrectionDisabled()
                .accessibilityIdentifier("history.query")
            if !query.isEmpty {
                Button {
                    query = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .accessibilityLabel("Clear search")
                .accessibilityIdentifier("history.reset")
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(focused ? Color.accentColor : Color.primary.opacity(0.14)))
    }
}

struct HistoryExcerpt {
    let content: AttributedString
    let canExpand: Bool

    init(entry: HistoryEntry, query: String, expanded: Bool) {
        let text = entry.text
        let match = entry.match(for: query) ?? text.startIndex..<text.startIndex
        let context = text.index(match.upperBound, offsetBy: -90, limitedBy: text.startIndex) ?? text.startIndex
        let bound = min(context, match.lowerBound, text.suffix(120).startIndex)
        let stop = text.index(bound, offsetBy: 120, limitedBy: text.endIndex) ?? text.endIndex
        var start = bound
        var clipped = max(stop, match.upperBound)
        let firstSpace = text[bound..<match.lowerBound].prefix(20).firstIndex(where: \.isWhitespace)
        let lastSpace = text[match.upperBound..<clipped].suffix(20).lastIndex(where: \.isWhitespace)
        if bound > text.startIndex, let firstSpace { start = text.index(after: firstSpace) }
        if clipped < text.endIndex, let lastSpace { clipped = lastSpace }
        let multiline = text.lazy.filter(\.isNewline).prefix(3).count == 3
        canExpand = start != text.startIndex || clipped != text.endIndex || multiline
        let lower = expanded ? text.startIndex : start
        let upper = expanded ? text.endIndex : clipped
        func fragment(_ slice: Substring) -> AttributedString {
            if multiline && !expanded { return AttributedString(String(slice.map { $0.isNewline ? " " : $0 })) }
            return AttributedString(String(slice))
        }
        var term = fragment(text[match])
        if !match.isEmpty { term.inlinePresentationIntent = .stronglyEmphasized }
        var result = AttributedString(lower == text.startIndex ? "" : "…")
        result.append(fragment(text[lower..<match.lowerBound]))
        result.append(term)
        result.append(fragment(text[match.upperBound..<upper]))
        if upper != text.endIndex { result.append(AttributedString("…")) }
        content = result
    }
}

struct HistoryRow: View {
    let entry: HistoryEntry
    let referenceDate: Date
    let query: String
    let copied: Bool
    let copy: () -> Void
    let remove: () -> Void
    @State private var expanded = false

    var body: some View {
        let excerpt = HistoryExcerpt(entry: entry, query: query, expanded: expanded)
        HStack(alignment: .top, spacing: 12) {
            HistoryTimestamp(entry: entry, referenceDate: referenceDate)
            VStack(alignment: .leading, spacing: 6) {
                Text(excerpt.content)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("history.phrase")
                if excerpt.canExpand {
                    Button {
                        expanded.toggle()
                    } label: {
                        Label(
                            expanded ? "Show Less" : "Show More",
                            systemImage: expanded ? "chevron.up" : "chevron.down")
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.medium))
                    .accessibilityIdentifier("history.expand")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: copy) {
                Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                    .frame(minWidth: 62)
            }
            .accessibilityIdentifier("history.copy")
            .help("Copy this phrase to the clipboard")
            Button(role: .destructive, action: remove) {
                Image(systemName: "trash")
            }
            .accessibilityLabel("Delete phrase")
            .accessibilityIdentifier("history.delete")
            .help("Delete this phrase from History")
        }
        .padding(.vertical, 13)
        .accessibilityElement(children: .contain)
    }
}

struct HistoryTimestamp: View {
    let entry: HistoryEntry
    let referenceDate: Date

    private static let formatter: RelativeDateTimeFormatter = {
        let format = RelativeDateTimeFormatter()
        format.unitsStyle = .abbreviated
        return format
    }()

    var relative: String {
        let elapsed = referenceDate.timeIntervalSince(entry.createdAt)
        if (0..<60).contains(elapsed) { return "Just now" }
        return Self.formatter.localizedString(for: entry.createdAt, relativeTo: referenceDate)
    }

    var body: some View {
        let created = entry.createdAt.formatted(date: .abbreviated, time: .shortened)
        let expires = entry.expiresAt.formatted(date: .abbreviated, time: .shortened)
        VStack(alignment: .leading, spacing: 4) {
            Text(relative).font(.callout.weight(.medium))
            Text(entry.createdAt, format: .dateTime.hour().minute())
                .font(.caption.monospacedDigit())
                .foregroundStyle(.primary.opacity(0.72))
        }
        .frame(width: 77, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .help("Saved \(created)\nExpires \(expires)")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Saved \(created). Expires \(expires).")
        .accessibilityValue(relative)
        .accessibilityIdentifier("history.timestamp")
    }
}
