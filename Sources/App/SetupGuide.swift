import DictationKit
import SwiftUI

struct SetupGuide: View {
    let coordinator: DictationCoordinator
    let navigation: SettingsNavigation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focused: SetupStep?
    private var step: SetupStep { navigation.step }
    private var preferences: PreferencesController { coordinator.preferences }
    private var canFinish: Bool { !preferences.needsReset && !coordinator.busy }

    var body: some View {
        VStack(spacing: 0) {
            progress
            GeometryReader { bounds in
                ScrollView {
                    content
                        .frame(maxWidth: step == .welcome ? 750 : 584)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: bounds.size.height, alignment: .center)
                }
                .scrollBounceBehavior(.basedOnSize)
                .id(step)
                .transition(.opacity)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: step)
            footer
        }
        .background(GuideBackground())
        .onChange(of: step) { _, current in focused = current }
    }

    private var progress: some View {
        HStack(spacing: 8) {
            ForEach(SetupStep.allCases) { item in
                if item != .welcome {
                    Rectangle().fill(Color.secondary.opacity(0.28)).frame(maxWidth: 34, maxHeight: 1)
                        .accessibilityHidden(true)
                }
                Button {
                    navigation.move(to: item)
                } label: {
                    HStack(spacing: 6) {
                        Text("\(item.rawValue + 1)")
                            .font(.system(.callout, design: .rounded, weight: .bold))
                            .foregroundStyle(step == item ? Color.white : GuideColor.detail)
                            .frame(width: 23, height: 23)
                            .background(
                                step == item ? GuideColor.berry : Color.secondary.opacity(0.11), in: Circle())
                        Text(item.name)
                            .fontWeight(item == step ? .semibold : .regular)
                            .foregroundStyle(item == step ? Color.primary : GuideColor.detail)
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Step \(item.rawValue + 1) of \(SetupStep.allCases.count), \(item.name)")
                .accessibilityAddTraits(item == step ? .isSelected : [])
                .accessibilityFocused($focused, equals: item)
                .accessibilityIdentifier("setup.step.\(item.rawValue)")
            }
        }
        .padding(.top, 16)
        .padding(.bottom, 4)
        .padding(.horizontal, 22)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        switch step {
        case .welcome:
            SetupWelcome { example in
                let selected =
                    example == .ukrainian
                    ? preferences.selectUkrainianSpeech() : preferences.selectBilingualSpeech()
                if selected { navigation.move(to: .speech) }
            }
            .disabled(coordinator.busy || coordinator.library.modifying || preferences.needsReset)
        case .speech: SetupSpeech(coordinator: coordinator, navigation: navigation)
        case .access: SetupAccess(preferences: preferences).disabled(coordinator.busy)
        case .controls:
            SetupControls(coordinator: coordinator, navigation: navigation)
                .disabled(coordinator.busy || coordinator.library.modifying)
        case .practice: SetupPractice(coordinator: coordinator, navigation: navigation)
        }
    }

    private var footer: some View {
        HStack(spacing: 18) {
            if let previous = step.previous {
                Button {
                    navigation.move(to: previous)
                } label: {
                    Label("Back", systemImage: "chevron.left")
                }
                .keyboardShortcut(
                    navigation.editingSpelling ? nil : KeyboardShortcut(.leftArrow, modifiers: .command)
                )
                .controlSize(.large)
                .accessibilityIdentifier("setup.back")
            }
            if coordinator.library.modifying {
                Button("Manage Transfer…") { navigation.inspect(.storage) }
            } else if step == .welcome {
                Label("On this Mac · No account required", systemImage: "lock")
                    .font(.callout)
                    .foregroundStyle(GuideColor.detail)
            }
            Spacer(minLength: 6)
            if step.next != nil {
                Button(preferences.value.onboardingComplete ? "Close Guide" : "Skip Setup") {
                    navigation.complete(preferences)
                }
                .buttonStyle(.plain)
                .disabled(!canFinish)
                .accessibilityIdentifier("setup.skip")
            }
            primaryButton
                .controlSize(.large)
                .buttonStyle(GuideActionStyle())
                .keyboardShortcut(navigation.editingSpelling ? nil : .defaultAction)
                .disabled(step.next == nil && !canFinish)
                .accessibilityIdentifier("setup.next")
        }
        .padding(.horizontal, 34)
        .padding(.top, 10)
        .padding(.bottom, 24)
    }

    private var primaryButton: some View {
        Button {
            if let next = step.next {
                navigation.move(to: next)
            } else {
                navigation.complete(preferences)
            }
        } label: {
            HStack(spacing: 8) {
                Text(step == .welcome ? "Get Started" : step == .practice ? "Finish" : "Continue")
                    .fontWeight(.semibold)
                Image(systemName: step.next == nil ? "checkmark" : "arrow.right").accessibilityHidden(true)
            }
            .frame(minWidth: 102)
        }
    }
}

struct GuideActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 19)
            .frame(minHeight: 37)
            .background(GuideColor.berry.gradient, in: Capsule())
            .overlay(Capsule().fill(.black.opacity(configuration.isPressed ? 0.18 : 0)))
            .opacity(enabled ? 1 : 0.52)
            .contentShape(Capsule())
    }
}

enum GuideColor {
    static let detail = Color.primary.opacity(0.75)
    static let berry = Color(red: 0.78, green: 0.105, blue: 0.24)
    static let coral = Color(red: 1, green: 0.36, blue: 0.22)
    static let pink = Color(red: 0.98, green: 0.16, blue: 0.44)
}

private struct GuideBackground: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduce

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
            if !reduce {
                LinearGradient(
                    colors: scheme == .dark
                        ? [Color(white: 0.10), Color(white: 0.14)]
                        : [Color.white, Color(red: 1, green: 0.985, blue: 0.97)],
                    startPoint: .top, endPoint: .bottom)
                RadialGradient(
                    colors: [GuideColor.coral.opacity(0.10), .clear],
                    center: .topLeading, startRadius: 0, endRadius: 450)
                RadialGradient(
                    colors: [GuideColor.pink.opacity(0.08), .clear],
                    center: .bottomTrailing, startRadius: 0, endRadius: 445)
            }
        }
        .accessibilityHidden(true)
    }
}

struct GuideTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 6) {
            Text(title)
                .font(.system(size: 31, weight: .bold, design: .rounded))
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.title3)
                .foregroundStyle(GuideColor.detail)
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

extension View {
    func guideInset(vertical: CGFloat = 18) -> some View {
        padding(.vertical, vertical)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.background, in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(.secondary.opacity(0.20)))
    }
}
