import AppKit
import DictationKit
import SwiftUI

enum ShortcutRehearsal: Equatable {
    case waiting, holding, pressAgain, verified, unavailable

    mutating func handle(_ action: KeyAction) {
        guard self != .unavailable else { return }
        switch action {
        case .begin: self = .holding
        case .finish:
            if self == .holding { self = .verified }
        case .toggle: self = self == .pressAgain ? .verified : .pressAgain
        case .cancel: self = .waiting
        }
    }

    mutating func reset() {
        if self != .unavailable { self = .waiting }
    }

    func hint(hold: Bool) -> String {
        switch self {
        case .waiting: hold ? "Try holding the keys. The mic stays off." : "Try your shortcut. The mic stays off."
        case .holding: "Got it. Release the keys to finish."
        case .pressAgain: "Press the shortcut again to finish."
        case .verified: "Shortcut works. Esc cancels a real recording."
        case .unavailable: "Shortcut unavailable. Choose another combination."
        }
    }
}

extension DictationCoordinator {
    func receivedShortcut(_ action: KeyAction) {
        if focusedSetup?() == .controls && !busy {
            rehearsal.handle(action)
            return
        }
        handle(action)
    }
}

struct ShortcutRehearsalView: View {
    let coordinator: DictationCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var settings: Preferences { coordinator.preferences.value }
    private var state: ShortcutRehearsal { coordinator.rehearsal }
    private var highlighted: Bool { state == .holding || state == .pressAgain }
    private var hint: String { state.hint(hold: settings.holdToTalk) }

    var body: some View {
        HStack(spacing: 13) {
            HStack(spacing: 5) {
                ForEach(settings.shortcut.title.split(separator: " "), id: \.self) { piece in
                    Text(String(piece))
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .frame(minWidth: 32, minHeight: 28)
                        .foregroundStyle(highlighted ? Color.white : Color.primary)
                        .background(
                            highlighted ? GuideColor.berry : Color(nsColor: .controlBackgroundColor),
                            in: RoundedRectangle(cornerRadius: 7)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.secondary.opacity(0.33)))
                        .shadow(color: .black.opacity(0.16), radius: 0, y: highlighted ? 0 : 2)
                        .offset(y: highlighted && !reduced ? 2 : 0)
                }
            }
            .animation(reduced ? nil : .easeOut(duration: 0.12), value: highlighted)
            if state == .verified {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
            Text(hint).foregroundStyle(GuideColor.detail)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(settings.shortcut.title). \(hint)")
        .onChange(of: state) { _, _ in
            guard NSWorkspace.shared.isVoiceOverEnabled else { return }
            NSAccessibility.post(
                element: NSApplication.shared, notification: .announcementRequested,
                userInfo: [.announcement: hint, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        }
        .onDisappear { coordinator.rehearsal.reset() }
    }
}
