import DictationKit
import SwiftUI

struct VocabularySettings: View {
    let preferences: PreferencesController
    @State private var draft = SpellingDraft()
    @State private var preview = ""
    @State private var confirmingRemoval = false

    private var vocabulary: Vocabulary? { preferences.value.vocabulary }

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader(
                title: "Vocabulary",
                text: "Use exact spellings with every speech model in Natural and Clean. "
                    + "Verbatim keeps the original words."
            )
            ScrollViewReader { scroll in
                Form {
                    Section(draft.original == nil ? "New spelling" : "Edit spelling") {
                        SpellingEditor(
                            preferences: preferences, draft: $draft, sample: preview,
                            sampleInput: $preview, cancel: reset, saved: reset
                        ).id("editor")
                        HStack {
                            if let vocabulary {
                                Toggle(
                                    "Use vocabulary",
                                    isOn: Binding(get: { vocabulary.enabled }, set: preferences.enableVocabulary)
                                )
                                .accessibilityIdentifier("words.enabled")
                            } else {
                                Button("Try an example") {
                                    draft.spelling = "Kubernetes"
                                    draft.heardAs = "кубернетес"
                                    preview = "Проверь кубернетес перед релизом."
                                }
                                .accessibilityIdentifier("words.example")
                                .disabled(!draft.isEmpty || !preview.isEmpty)
                            }
                            Spacer()
                            Text("Saved on this Mac only").font(.callout).foregroundStyle(.secondary)
                        }
                    }
                    if let vocabulary {
                        entries(vocabulary, scroll: scroll)
                    } else {
                        Section {
                            Label(
                                "Your list is empty. Add a spelling to start using it.",
                                systemImage: "text.book.closed"
                            )
                            .foregroundStyle(.secondary)
                        }
                    }
                }
                .formStyle(.grouped)
            }
        }
        .confirmationDialog(
            "Remove every saved spelling from this Mac?", isPresented: $confirmingRemoval,
            titleVisibility: .visible
        ) {
            Button("Remove All", role: .destructive) {
                if preferences.saveVocabulary(nil) { reset() }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func reset() {
        draft = SpellingDraft()
        preview = ""
    }

    private func entries(_ vocabulary: Vocabulary, scroll: ScrollViewProxy) -> some View {
        Section {
            ForEach(vocabulary.entries) { entry in
                HStack(spacing: 14) {
                    VStack(alignment: .leading) {
                        Text(entry.spelling).fontWeight(.medium).lineLimit(2)
                        if let heardAs = entry.heardAs {
                            Text("Also matches “\(heardAs)”").foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 4)
                    Button("Edit") {
                        draft = SpellingDraft(entry)
                        scroll.scrollTo("editor", anchor: .top)
                    }
                    .accessibilityLabel("Edit \(entry.spelling)")
                    .accessibilityIdentifier("words.edit")
                    .disabled(draft.original != nil || !draft.isEmpty)
                    Button(role: .destructive) {
                        if preferences.removeSpelling(entry), draft.original == entry { reset() }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("Remove \(entry.spelling)")
                    .accessibilityIdentifier("words.remove")
                }
            }
        } header: {
            HStack {
                Text("Saved spellings · \(vocabulary.entries.count) of \(Vocabulary.limit)")
                Spacer()
                Button("Remove All…", role: .destructive) { confirmingRemoval = true }
                    .buttonStyle(.link)
                    .accessibilityIdentifier("words.removeAll")
            }
        }
    }
}

struct SpellingEditor: View {
    let preferences: PreferencesController
    @Binding var draft: SpellingDraft
    let sample: String
    var sampleInput: Binding<String>?
    let cancel: () -> Void
    let saved: () -> Void

    private var proposal: Result<Vocabulary, any Error> {
        Result { try draft.updating(preferences.value.vocabulary) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                field("Write as", "Kubernetes", $draft.spelling, "words.spelling")
                field("Also match (optional)", "кубернетес", $draft.heardAs, "words.alias")
            }
            Text("Up to \(Vocabulary.wordLimit) words and \(Vocabulary.length) characters in each field.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let sampleInput {
                field("Test a phrase", "Проверь кубернетес", sampleInput, "words.preview")
            }
            if !draft.isEmpty, case .failure(let error) = proposal {
                Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("words.error")
            } else if !sample.isEmpty && (sampleInput != nil || !draft.isEmpty) {
                preview
            }
            HStack {
                Spacer()
                if !draft.isEmpty || draft.original != nil || !sample.isEmpty {
                    Button("Cancel", action: cancel).accessibilityIdentifier("words.cancel")
                }
                Button(draft.original == nil ? "Add Spelling" : "Save Changes", action: save)
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("words.save")
                    .disabled(!canSave)
            }
        }
    }

    private var canSave: Bool {
        if case .success = proposal { return true }
        return false
    }

    private func field(_ title: String, _ hint: String, _ text: Binding<String>, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).fontWeight(.medium)
            TextField(title, text: text, prompt: Text(hint))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .accessibilityIdentifier(id)
                .onSubmit(save)
        }
    }

    private var preview: some View {
        let current = preferences.value.vocabulary
        let output: String
        if case .success(let list) = proposal {
            output = list.applying(to: sample)
        } else {
            output = current?.applying(to: sample) ?? sample
        }
        let label = current?.enabled == false ? "Vocabulary is paused" : "Spelling preview"
        return VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.callout)
                .foregroundStyle(.secondary)
            Text(output)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel("\(label). \(output)")
        .accessibilityIdentifier("words.result")
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
    }

    private func save() {
        guard case .success(let next) = proposal else { return }
        if preferences.saveVocabulary(next) { saved() }
    }
}
