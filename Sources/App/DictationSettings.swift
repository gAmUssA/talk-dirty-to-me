import DictationKit
import SwiftUI

struct DictationSettings: View {
    let preferences: PreferencesController

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(title: "Dictation", text: "Choose how to start, speak and finish.")
            Form {
                Section("Keyboard") {
                    Picker("Shortcut", selection: preferences.binding(\.shortcut)) {
                        ForEach(Shortcut.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("Recording", selection: preferences.binding(\.holdToTalk)) {
                        Text("Press to toggle").tag(false)
                        Text("Hold to talk").tag(true)
                    }
                    LabeledContent("Discard recording", value: "Escape")
                }
                Section("Input") {
                    InputPicker(preferences: preferences)
                    if !preferences.allowsRecording {
                        Button("Allow Microphone Access…") { preferences.requestMicrophone() }
                    }
                    Toggle("Play start and finish sounds", isOn: preferences.binding(\.sounds))
                }
                Section("Transcription") {
                    StylePicker(preferences: preferences)
                }
                Section {
                    Toggle(
                        "Launch at login",
                        isOn: Binding(
                            get: { preferences.login }, set: { preferences.setLogin($0) }
                        ))
                }
            }
            .formStyle(.grouped)
        }
    }
}

struct InputPicker: View {
    let preferences: PreferencesController
    @State private var checking = false

    var body: some View {
        Picker("Microphone", selection: preferences.binding(\.microphone)) {
            Text("System default").tag(String?.none)
            let available = preferences.inputs.map(\.id)
            if let selected = preferences.value.microphone, !available.contains(selected) {
                Text("Unavailable microphone").tag(Optional(selected))
            }
            ForEach(preferences.inputs) { Text($0.name).tag(Optional($0.id)) }
        }
        .disabled(!preferences.allowsRecording)
        if preferences.allowsRecording {
            HStack {
                Button("Check Input…") {
                    preferences.inputCheck.begin(device: preferences.value.microphone)
                    checking = true
                }
                .accessibilityIdentifier("input.check")
                .popover(isPresented: $checking) {
                    InputCheckView(preferences: preferences)
                }
                .onChange(of: checking) { _, visible in
                    if !visible { preferences.inputCheck.clear() }
                }
                .onDisappear { preferences.inputCheck.clear() }
                if let uid = preferences.value.microphone {
                    Text("Channel \(preferences.value.channel(for: uid))").foregroundStyle(.secondary)
                } else {
                    Text("Check levels and choose a channel").foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct StylePicker: View {
    let preferences: PreferencesController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Style", selection: preferences.binding(\.style)) {
                ForEach(TranscriptStyle.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            Text(preferences.value.style.detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct PrivacySettings: View {
    let preferences: PreferencesController
    var showHistory: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(title: "Privacy", text: "You decide when to record and how to insert text.")
            Form {
                Section("Access") {
                    permission("Microphone", granted: preferences.allowsRecording) {
                        preferences.requestMicrophone()
                    }
                    permission("Type into other apps", granted: preferences.allowsInsertion) {
                        preferences.requestInsertion()
                    }
                    if preferences.allowsInsertion {
                        Button("Open Privacy & Security…") { preferences.openPrivacy("Accessibility") }
                    } else {
                        TypingAccessHelp(preferences: preferences)
                    }
                }
                copyLast
                Section {
                    Text(
                        "Choose Check Editor in the waveform menu to test a field without recording. "
                            + "Review Report shows exactly what you can copy for support."
                    )
                    Toggle("Allow temporary paste", isOn: preferences.binding(\.autoPaste))
                        .accessibilityIdentifier("privacy.autoPaste")
                    Text(
                        "Dictation briefly uses the clipboard in ChatGPT, Grok Bot and Claude Desktop chats, "
                            + "the VS Code editor and web forms in Safari, Chrome and Brave. "
                            + "It restores the clipboard unless you copy something else. "
                            + "With temporary paste off, choose Copy after dictating."
                    )
                    .accessibilityIdentifier("privacy.pasteHelp")
                    Text(
                        "Terminal, iTerm2, Ghostty and Rex paste one line at a time. "
                            + "Review the text before pressing Return. For a password, skip dictation.")
                    Text(
                        "If the field changes or typing access is off, choose Copy or discard the text. "
                            + "Detected password fields block dictation.")
                } header: {
                    Text("Text insertion")
                }
                Section("On this Mac") {
                    Label("Up to 60 seconds per recording", systemImage: "timer")
                    Label("Audio stays in memory. Text history is optional.", systemImage: "lock")
                    Label("Models run locally. Downloads require internet.", systemImage: "desktopcomputer")
                }
            }
            .formStyle(.grouped)
            .onAppear { preferences.refreshInsertion() }
        }
    }

    private var copyLast: some View {
        Section {
            Toggle(
                "Copy Last Dictation",
                isOn: Binding(
                    get: { preferences.value.copyLast != nil },
                    set: { preferences.set(\.copyLast, $0 ? .menuOnly : nil) })
            )
            .accessibilityIdentifier("privacy.copyLast")
            Text(
                "Keep one confirmed or copied phrase in memory for 10 minutes. "
                    + "Clear it from the waveform menu, turn this off or quit to forget it sooner.")
            if preferences.value.copyLast != nil {
                Picker("Copy shortcut", selection: preferences.binding(\.copyLast)) {
                    ForEach(CopyLastShortcut.allCases) { Text($0.title).tag(Optional($0)) }
                }
                .accessibilityIdentifier("privacy.copyShortcut")
                Text("The shortcut copies pending text first. It never types or pastes.")
            }
            if let showHistory {
                LabeledContent("Searchable text on this Mac") {
                    Button("Manage History…", action: showHistory)
                        .accessibilityIdentifier("privacy.history")
                }
            }
        } header: {
            Text("Recovery")
        }
    }

    private func permission(_ name: String, granted: Bool, action: @escaping () -> Void) -> some View {
        LabeledContent(name) {
            if granted {
                StatusLabel(title: "Allowed", ready: true)
            } else {
                Button("Set Up…", action: action).accessibilityLabel("Set up \(name)")
            }
        }
    }
}
