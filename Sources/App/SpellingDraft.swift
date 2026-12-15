import DictationKit
import Foundation

struct SpellingDraft: Equatable {
    let original: Vocabulary.Entry?
    var spelling: String
    var heardAs: String

    init(_ entry: Vocabulary.Entry? = nil) {
        original = entry
        spelling = entry?.spelling ?? ""
        heardAs = entry?.heardAs ?? ""
    }

    var isEmpty: Bool { spelling.isEmpty && heardAs.isEmpty }

    func updating(_ vocabulary: Vocabulary?) throws -> Vocabulary {
        let new = try Vocabulary.Entry(spelling, heardAs: heardAs)
        var entries = vocabulary?.entries ?? []
        if let original {
            guard let index = entries.firstIndex(of: original) else { throw Vocabulary.Failure.missing }
            entries[index] = new
        } else {
            entries.append(new)
        }
        return try Vocabulary(entries, enabled: vocabulary?.enabled ?? true)
    }
}

extension PreferencesController {
    @discardableResult
    func saveVocabulary(_ vocabulary: Vocabulary?) -> Bool {
        guard !needsReset else { return false }
        set(\.vocabulary, vocabulary)
        return issue == nil && value.vocabulary == vocabulary
    }

    func enableVocabulary(_ enabled: Bool) {
        guard let vocabulary = value.vocabulary else { return }
        do {
            saveVocabulary(try Vocabulary(vocabulary.entries, enabled: enabled))
        } catch { issue = error.localizedDescription }
    }

    @discardableResult
    func removeSpelling(_ entry: Vocabulary.Entry) -> Bool {
        guard let current = value.vocabulary, current.entries.contains(entry) else {
            issue = Vocabulary.Failure.missing.localizedDescription
            return false
        }
        let remaining = current.entries.filter { $0 != entry }
        do {
            return try saveVocabulary(remaining.isEmpty ? nil : Vocabulary(remaining, enabled: current.enabled))
        } catch {
            issue = error.localizedDescription
            return false
        }
    }
}
