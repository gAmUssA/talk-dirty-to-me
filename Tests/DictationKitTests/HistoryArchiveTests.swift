import Foundation
import Testing

@testable import DictationKit

private let start = Date(timeIntervalSince1970: 1_600_000_000)
private func request(_ value: Int) throws -> UUID {
    let suffix = String(format: "%012d", value)
    return try #require(UUID(uuidString: "1794DD37-5F1B-456A-AB85-\(suffix)"))
}

@Test func historyExpiresExactlyOnDeadlineAndCannotBeExtendedRetroactively() throws {
    var archive = HistoryArchive(retention: .day)
    let first = try request(1)
    let second = try request(2)
    try archive.apply(.save(id: first, createdAt: start, text: "First"), at: start)
    let later = start.addingTimeInterval(4_000)
    try archive.apply(.retain(.week), at: later)
    try archive.apply(.save(id: second, createdAt: later, text: "Second"), at: later)
    try archive.validate()
    #expect(
        archive.entries.map(\.expiresAt) == [later.addingTimeInterval(604_800), start.addingTimeInterval(86_400)])
    #expect(archive.matching("", at: start.addingTimeInterval(86_399)).count == 2)
    #expect(archive.matching("", at: start.addingTimeInterval(86_400)).map(\.id) == [second])
    try archive.apply(.retain(.hour), at: later)
    #expect(archive.entries.map(\.id) == [second])
    #expect(archive.entries.first?.expiresAt == later.addingTimeInterval(3_600))
    try archive.apply(.expire, at: later.addingTimeInterval(3_600))
    #expect(archive.entries.isEmpty)
    try archive.apply(.save(id: first, createdAt: start, text: "Late receipt"), at: later)
    try archive.apply(.save(id: second, createdAt: later, text: "Future receipt"), at: start)
    #expect(archive.entries.isEmpty)
}

@Test func historySearchPreservesBilingualTextAndIgnoresCaseAndAccents() throws {
    var archive = HistoryArchive(retention: .hour)
    let id = try request(1)
    let text = "Проверь Swift в Café 🎙"
    try archive.apply(.save(id: id, createdAt: start, text: text), at: start)
    try archive.apply(.save(id: id, createdAt: start, text: "Duplicate"), at: start)
    for query in ["", "  ", "ПРОВЕРЬ", "swift В", " CAFÉ ", "cafe", "🎙"] {
        #expect(archive.matching(query, at: start).map(\.text) == [text])
    }
    #expect(archive.matching("Other", at: start).isEmpty)
    let saved = try #require(archive.entries.first)
    let range = try #require(saved.match(for: "  CAFE "))
    #expect(saved.text[range] == "Café")
    #expect(saved.match(for: " \n") == nil)
    #expect(saved.match(for: "missing") == nil)
    #expect(archive.matching("", at: start.addingTimeInterval(-1)).isEmpty)
    try archive.apply(.pause(true), at: start)
    try archive.apply(.save(id: request(2), createdAt: start, text: "Private"), at: start)
    #expect(archive.matching("", at: start).map(\.id) == [id])
    try archive.apply(.delete(id), at: start)
    #expect(archive.matching("Swift", at: start).isEmpty)
    #expect(archive.paused)
}

@Test func historyCapsTheNumberAndByteSizeOfSavedPhrases() throws {
    var archive = HistoryArchive(retention: .day)
    let now = start.addingTimeInterval(150)
    try archive.apply(.save(id: request(1), createdAt: start, text: " \n\t"), at: now)
    #expect(archive.entries.isEmpty)
    let largest = String(repeating: "Я", count: 8_192)
    let id = try request(1)
    #expect(throws: HistoryFailure.tooLong) {
        try archive.apply(.save(id: id, createdAt: start, text: largest + "!"), at: now)
    }
    try archive.apply(.save(id: id, createdAt: start, text: largest), at: now)
    #expect(archive.entries.first?.text == largest)
    for number in (2...101).reversed() {
        let time = start.addingTimeInterval(Double(number))
        try archive.apply(.save(id: request(number), createdAt: time, text: String(number)), at: now)
    }
    try archive.validate()
    #expect(archive.entries.count == 100)
    #expect(archive.entries.first?.text == "101")
    #expect(archive.entries.last?.text == "2")
    try archive.apply(.clear, at: now)
    #expect(archive.entries.isEmpty)
    #expect(!archive.paused)
    #expect(archive.retention == .day)
}
