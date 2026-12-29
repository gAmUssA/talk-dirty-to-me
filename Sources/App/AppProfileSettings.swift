import AppKit
import DictationKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
enum AppProfilePicker {
    static func panel(for profile: DictationProfile) -> NSOpenPanel {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        panel.prompt = "Assign"
        panel.message = "Use “\(profile.name)” when dictating in this app. This replaces its previous assignment."
        return panel
    }

    static func assign(_ profile: DictationProfile, using preferences: PreferencesController) {
        let panel = panel(for: profile)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        assign(profile, app: url, using: preferences)
    }

    static func assign(_ profile: DictationProfile, app url: URL, using preferences: PreferencesController) {
        guard url.isFileURL, url.pathExtension.lowercased() == "app", let bundle = Bundle(url: url),
            bundle.object(forInfoDictionaryKey: "CFBundlePackageType") as? String == "APPL",
            let bundleID = bundle.bundleIdentifier
        else {
            preferences.issue = AppProfiles.Failure.invalidApp.localizedDescription
            return
        }
        preferences.assign(profile, to: bundleID)
    }
}

struct AppProfileSettings: View {
    let preferences: PreferencesController
    let rules: AppProfiles
    let profiles: DictationProfiles

    var body: some View {
        Section("App profiles") {
            Toggle(isOn: preferences.binding(\.usesAppProfiles)) {
                Text("Use app profiles")
                Text("Applies when dictation starts in a verified editor. Choosing a profile manually pauses this.")
                    .foregroundStyle(GuideColor.detail)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.switch)
            .accessibilityIdentifier("profiles.automatic")
            ForEach(rules.entries) { assignment in
                AppProfileRow(preferences: preferences, profiles: profiles, assignment: assignment)
            }
        }
    }
}

private struct AppProfileRow: View {
    let preferences: PreferencesController
    let profiles: DictationProfiles
    let assignment: AppProfiles.Assignment
    @State private var appURL: URL?

    private var name: String {
        appURL?.deletingPathExtension().lastPathComponent ?? assignment.bundleID
    }

    private var selection: Binding<String> {
        Binding(
            get: { assignment.profile },
            set: { name in
                guard let choice = profiles.entries.first(where: { $0.name == name }) else { return }
                preferences.assign(choice, to: assignment.bundleID)
            })
    }

    var body: some View {
        HStack(spacing: 10) {
            if let appURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: appURL.path))
                    .resizable().frame(width: 24, height: 24).accessibilityHidden(true)
            } else {
                Image(systemName: "app.dashed").frame(width: 24, height: 24).accessibilityHidden(true)
            }
            Text(name).lineLimit(1).truncationMode(.middle).help(assignment.bundleID)
            Spacer(minLength: 4)
            Picker("Profile for \(name)", selection: selection) {
                ForEach(profiles.entries) { profile in
                    Text(profile.name).tag(profile.name)
                }
            }
            .labelsHidden()
            .frame(maxWidth: 185)
            .accessibilityIdentifier("profiles.assignment.\(assignment.bundleID)")
            Button {
                preferences.assign(nil, to: assignment.bundleID)
            } label: {
                Image(systemName: "minus.circle")
            }
            .accessibilityLabel("Remove assignment for \(name)")
            .accessibilityIdentifier("profiles.unassign.\(assignment.bundleID)")
            .help("Use the default settings in \(name)")
        }
        .task(id: assignment.bundleID) {
            appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: assignment.bundleID)
        }
    }
}
