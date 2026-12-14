import SwiftUI

enum TypingAccess {
    static var pane: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return pane(major: version.majorVersion, minor: version.minorVersion)
    }

    static func pane(major: Int, minor: Int) -> String {
        if major < 27 { return "Accessibility" }
        if major == 27 && minor < 3 { return "Device Control and Data Access" }
        return "System & App Protection Override"
    }
}

struct TypingAccessHelp: View {
    let preferences: PreferencesController
    @State private var checked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("In Privacy & Security → \(TypingAccess.pane), allow Talk Dirty to Me to type.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Open Settings…") { preferences.openPrivacy("Accessibility") }
                    .accessibilityLabel("Open \(TypingAccess.pane) settings")
                Button("Show App in Finder") { preferences.revealApp() }
                    .accessibilityIdentifier("typing.reveal")
                Button("Check Again") {
                    preferences.refreshInsertion()
                    checked = true
                }
                .accessibilityIdentifier("typing.refresh")
            }
            if checked && !preferences.allowsInsertion {
                Label("macOS still reports no access for this copy.", systemImage: "exclamationmark.circle")
                    .foregroundStyle(.primary)
                    .accessibilityIdentifier("typing.denied")
            }
            Text(
                "Already enabled? The entry may belong to an older copy. Save any pending text with Copy, "
                    + "remove just this app with −, then add the copy shown in Finder with +. Reopen the app."
            )
            .font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .task { await preferences.waitForInsertionAccess() }
    }
}
