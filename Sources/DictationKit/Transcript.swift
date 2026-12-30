import Foundation

public protocol TextProcessingProvider: Sendable {
    func supports(_ text: String, using engine: TextEngine) async -> Bool
    func approve(_ edit: CleanupEdit, using engine: TextEngine) async throws -> Bool
}

public struct Transcript: Equatable, Sendable {
    public enum Outcome: String, Equatable, Sendable {
        case direct, unchanged, approved, declined, fallback
    }

    public let text: String
    public let outcome: Outcome
    public let processor: TextEngine
    public let notice: String?
    public let beforeVocabulary: String?

    public init(
        _ text: String, processor: TextEngine = .none, notice: String? = nil, outcome: Outcome = .direct,
        beforeVocabulary: String? = nil
    ) {
        self.text = text
        self.outcome = outcome
        self.processor = processor
        self.notice = notice
        self.beforeVocabulary = beforeVocabulary
    }

    public func applyingVocabulary(_ settings: Preferences) -> Transcript {
        guard settings.allowsVocabulary, outcome != .fallback, let vocabulary = settings.vocabulary else {
            return self
        }
        let original = beforeVocabulary ?? text
        let revised = vocabulary.applying(to: original)
        return Transcript(
            revised, processor: processor, notice: notice, outcome: outcome,
            beforeVocabulary: revised == original ? nil : original)
    }
}

public enum TranscriptRules {
    public static func natural(_ raw: String) -> String {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacing(/[ \t]+/, with: " ").replacing(/[ ]+(?=[,.!?;:])/, with: "")
        text = punctuateSpeech(text)
        guard let first = text.first else { return "" }
        let head = text.prefix { !$0.isWhitespace }
        let hasIdentifier =
            head.contains(where: { "/@_.:".contains($0) }) || head.dropFirst().contains(where: \.isUppercase)
        if first.isLowercase && !hasIdentifier { text = first.uppercased() + text.dropFirst() }
        let last = text.split(whereSeparator: \.isWhitespace).last ?? ""
        let literal = last.contains(where: { "/@.".contains($0) }) || (last == head && last.contains("_"))
        if let character = text.last, !literal, character.isLetter || character.isNumber {
            text += "."
        }
        return text
    }

    private static func punctuateSpeech(_ text: String) -> String {
        guard !text.contains(where: \.isNewline) else { return text }
        let words = text.split(separator: " ").map(String.init)
        guard words.count > 1 else { return text }
        var result = words
        var opening = true
        for index in words.indices {
            let word = words[index]
            let hesitation = CleanupEdit.isHesitation(word, after: words[..<index])
            if hesitation, index > 0, let last = result[index - 1].last, last.isLetter || last.isNumber {
                result[index - 1] += ","
            }
            let next = index + 1
            if next < words.count, word.last?.isLetter == true {
                let restart =
                    opening && word.count > 1 && word.allSatisfy(\.isLetter)
                    && word.dropFirst().allSatisfy(\.isLowercase) && word.lowercased() == words[next]
                if hesitation || restart { result[index] += "," }
            }
            if !hesitation { opening = false }
        }
        return result.joined(separator: " ")
    }

    public static func languages(_ text: String) -> Set<String> {
        var result = Set<String>()
        for scalar in text.unicodeScalars where CharacterSet.letters.contains(scalar) {
            switch scalar.value {
            case 65...90, 97...122: result.insert("en")
            case 0x0400...0x04FF: result.insert("ru")
            default: result.insert("und")
            }
        }
        return result
    }

    public static func candidates(for settings: Preferences) -> [TextEngine] {
        guard settings.style == .clean, settings.language != .ukrainian else { return [] }
        switch settings.text {
        case .none: return []
        case .qwen: return [.qwen]
        case .apple, .automatic: return settings.fallbackToQwen ? [.apple, .qwen] : [.apple]
        }
    }

    public static func accepts(_ proposal: String, for original: String) -> Bool {
        guard !proposal.isEmpty, !proposal.contains(where: \.isNewline) else { return false }
        return proposal == original || proposal == natural(original)
            || proposal == CleanupEdit(original)?.proposed
    }
}

public struct TranscriptProcessor: Sendable {
    private let provider: any TextProcessingProvider
    public init(provider: any TextProcessingProvider) { self.provider = provider }

    public func process(_ raw: String, settings: Preferences) async throws -> Transcript {
        try Task.checkCancellation()
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw DictationError.silence }
        let formatted: Transcript
        switch settings.style {
        case .verbatim: return Transcript(raw)
        case .natural: formatted = Transcript(TranscriptRules.natural(raw))
        case .clean: formatted = try await clean(raw, settings: settings)
        }
        try Task.checkCancellation()
        return formatted.applyingVocabulary(settings)
    }

    private func clean(_ raw: String, settings: Preferences) async throws -> Transcript {
        guard settings.text != .none else { return Transcript(raw) }
        if settings.language == .ukrainian {
            return Transcript(TranscriptRules.natural(raw), outcome: .unchanged)
        }
        let edit = CleanupEdit(raw)
        for engine in TranscriptRules.candidates(for: settings) {
            try Task.checkCancellation()
            guard await provider.supports(raw, using: engine) else { continue }
            try Task.checkCancellation()
            guard let edit else { return Transcript(TranscriptRules.natural(raw), outcome: .unchanged) }
            do {
                let approved = try await provider.approve(edit, using: engine)
                try Task.checkCancellation()
                let fallback = engine == .qwen && settings.text == .apple
                let selected = approved ? edit.proposed : TranscriptRules.natural(raw)
                guard TranscriptRules.accepts(selected, for: raw) else { continue }
                return Transcript(
                    selected, processor: engine, notice: fallback ? "Used local Qwen cleanup." : nil,
                    outcome: approved ? .approved : .declined)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try Task.checkCancellation()
                continue
            }
        }
        try Task.checkCancellation()
        return Transcript(
            raw, notice: "No safe cleanup was available. Kept the original words.", outcome: .fallback)
    }
}
