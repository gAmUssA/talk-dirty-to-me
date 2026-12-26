import DictationKit
import Foundation
import Observation

enum SetupStep: Int, CaseIterable, Identifiable {
    case welcome, speech, access, controls, practice
    var id: Int { rawValue }

    var name: String {
        switch self {
        case .welcome: "Welcome"
        case .speech: "Speech"
        case .access: "Access"
        case .controls: "Controls"
        case .practice: "Practice"
        }
    }

    var next: SetupStep? { SetupStep(rawValue: rawValue + 1) }
    var previous: SetupStep? { SetupStep(rawValue: rawValue - 1) }
}

extension PreferencesController {
    var launchPage: SettingsPage? {
        if needsReset { return .overview }
        if !value.onboardingComplete { return .setup }
        return issue == nil ? nil : .overview
    }
}

@MainActor @Observable
final class SettingsNavigation {
    var page: SettingsPage = .overview {
        didSet {
            if page != oldValue { comparingModels = false }
            if oldValue == .setup && page != .setup { endPractice() }
        }
    }
    private(set) var step: SetupStep = .welcome
    private(set) var returnToGuide = false
    private(set) var windowSession = UUID()
    var editingSpelling = false
    var comparingModels = false
    @ObservationIgnored var closeWindow: (() -> Void)?
    @ObservationIgnored var leavePractice: (() -> Void)?

    func openGuide() {
        returnToGuide = false
        page = .setup
    }

    func close() {
        comparingModels = false
        endPractice()
        if page == .history { page = .overview }
        windowSession = UUID()
    }

    func endPractice() {
        editingSpelling = false
        leavePractice?()
    }

    func inspect(_ destination: SettingsPage) {
        returnToGuide = true
        page = destination
    }

    func move(to step: SetupStep) {
        if self.step == .practice && step != .practice { endPractice() }
        self.step = step
    }

    func complete(_ preferences: PreferencesController) {
        guard !preferences.needsReset else { return }
        if !preferences.value.onboardingComplete {
            preferences.set(\.onboardingComplete, true)
            guard preferences.value.onboardingComplete else { return }
        }
        move(to: .welcome)
        returnToGuide = false
        page = .overview
        closeWindow?()
    }
}
