import Foundation

public struct Vocabulary: Codable, Equatable, Sendable {
    public static let limit = 64
    public static let length = 64
    public static let wordLimit = 6

    public enum Failure: LocalizedError {
        case count, length, invalid, duplicate, redundant, missing

        public var errorDescription: String? {
            switch self {
            case .count: "Save between 1 and \(Vocabulary.limit) spellings."
            case .length: "Use up to \(Vocabulary.wordLimit) words and \(Vocabulary.length) characters per field."
            case .invalid: "Enter a name with letters. Numbers, spaces, internal dots, hyphens, C++ and C# are OK."
            case .duplicate: "This name or alias is already in your vocabulary. Edit the existing spelling."
            case .redundant: "Capitalization is automatic. Leave the alias empty for a case change."
            case .missing: "This spelling changed. Close the editor and try again."
            }
        }
    }

    public struct Entry: Codable, Equatable, Sendable, Identifiable {
        public var id: String { spelling }
        public let spelling: String
        public let heardAs: String?

        public init(_ spelling: String, heardAs: String = "") throws {
            self.spelling = try Self.validate(spelling)
            if heardAs.allSatisfy({ $0 == " " }) {
                self.heardAs = nil
            } else {
                let alias = try Self.validate(heardAs)
                guard alias.lowercased() != self.spelling.lowercased() else { throw Failure.redundant }
                self.heardAs = alias
            }
        }

        public init(from decoder: any Decoder) throws {
            let record = try decoder.container(keyedBy: CodingKeys.self)
            let name = try record.decode(String.self, forKey: .spelling)
            let alias = try record.decodeIfPresent(String.self, forKey: .heardAs)
            try self.init(name, heardAs: alias ?? "")
            guard spelling == name, alias == heardAs else { throw Failure.invalid }
        }

        private static func validate(_ raw: String) throws -> String {
            guard raw.utf8.count <= 256 else { throw Failure.length }
            let words = raw.precomposedStringWithCanonicalMapping.split(separator: " ")
            let value = words.joined(separator: " ")
            guard value.count <= Vocabulary.length, words.count <= Vocabulary.wordLimit else {
                throw Failure.length
            }
            guard value.contains(where: \.isLetter), words.allSatisfy(validWord) else { throw Failure.invalid }
            return value
        }

        private static func validWord(_ word: Substring) -> Bool {
            var stem = word
            if stem.hasSuffix("++") {
                stem = stem.dropLast(2)
            } else if stem.hasSuffix("#") {
                stem = stem.dropLast()
            }
            var separatorAllowed = false
            for character in stem {
                if character == "." || character == "-" {
                    guard separatorAllowed else { return false }
                    separatorAllowed = false
                } else {
                    guard character.isLetter || character.isNumber,
                        character.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) })
                    else { return false }
                    separatorAllowed = true
                }
            }
            return separatorAllowed
        }
    }

    public let entries: [Entry]
    public let enabled: Bool
    private let names: [String: String]

    private enum CodingKeys: String, CodingKey { case entries, enabled }

    public init(_ entries: [Entry], enabled: Bool = true) throws {
        guard (1...Self.limit).contains(entries.count) else { throw Failure.count }
        var names: [String: String] = [:]
        for entry in entries {
            for name in [entry.spelling, entry.heardAs].compactMap({ $0 }) {
                let key = name.lowercased()
                guard names[key] == nil else { throw Failure.duplicate }
                names[key] = entry.spelling
            }
        }
        self.entries = entries
        self.enabled = enabled
        self.names = names
    }

    public init(from decoder: any Decoder) throws {
        let record = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            record.decode([Entry].self, forKey: .entries),
            enabled: record.decode(Bool.self, forKey: .enabled))
    }
}

extension Vocabulary {
    private struct Word {
        let text: Substring
        let joinsPrevious: Bool
    }

    public func applying(to source: String) -> String {
        guard enabled, !source.isEmpty else { return source }
        let words = Self.words(in: source)
        var result = ""
        var cursor = source.startIndex
        var index = 0
        while index < words.count {
            guard let match = bestMatch(in: words, startingAt: index) else {
                index += 1
                continue
            }
            result += source[cursor..<words[index].text.startIndex]
            result += match.spelling
            cursor = words[match.last].text.endIndex
            index = match.last + 1
        }
        result += source[cursor...]
        return result
    }

    private func bestMatch(in words: [Word], startingAt start: Int) -> (last: Int, spelling: String)? {
        var best: (Int, String)?
        var phrase = ""
        for index in start..<min(words.count, start + Self.wordLimit) {
            guard index == start || words[index].joinsPrevious else { break }
            if index != start { phrase.append(" ") }
            phrase += words[index].text.lowercased()
            if let spelling = names[phrase] { best = (index, spelling) }
        }
        return best
    }

    private static func words(in text: String) -> [Word] {
        var words: [Word] = []
        var inCode = false
        for token in text.split(whereSeparator: \.isWhitespace) {
            let protected = inCode || token.contains("`")
            if token.count(where: { $0 == "`" }) % 2 == 1 { inCode.toggle() }
            guard !protected else { continue }
            // Only peel sentence punctuation. Keep paths, flags, addresses and identifiers in one piece.
            var word = token.drop(while: { "«“\"(".contains($0) })
            while let tail = word.last, "»”\").,!?;:…".contains(tail) { word = word.dropLast() }
            guard !word.isEmpty, word.utf8.count <= 256 else { continue }
            let joins = words.last.map { previous in
                text[previous.text.endIndex..<word.startIndex].allSatisfy { $0 == " " }
            }
            words.append(Word(text: word, joinsPrevious: joins == true))
        }
        return words
    }
}
