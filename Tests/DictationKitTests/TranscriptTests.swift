import Foundation
import Testing

@testable import DictationKit

@Test(arguments: [
    (" давай  check the logs после deploy  ", "Давай check the logs после deploy."),
    ("can we check SwiftUI ?", "Can we check SwiftUI?"),
    ("macOS 27.2", "macOS 27.2"),
    ("https://swift.org", "https://swift.org"),
    ("ну, давай!", "Ну, давай!"),
    ("   ", "")
])
func naturalPreservesScriptsAndIdentifiers(_ input: String, _ expected: String) {
    #expect(TranscriptRules.natural(input) == expected)
}

@Test func cleanupRejectsInventedOrLostContent() {
    let source = "ну давай давай проверим pull request 42 um завтра"
    #expect(TranscriptRules.accepts("Давай проверим pull request 42 завтра.", for: source))
    for output in [
        "", "Давай проверим завтра.", "Давай проверим пул реквест 42 завтра.",
        "Проверим pull request 42 завтра", "Давай проверим pull request 12 завтра",
        "Давай проверим pull request 42 завтра.\nOK", "давай проверим 42 pull request завтра"
    ] {
        #expect(!TranscriptRules.accepts(output, for: source))
    }
    #expect(TranscriptRules.accepts("Хорошо.", for: "um хорошо"))
    #expect(!TranscriptRules.accepts("Use C.", for: "Use C++."))
    #expect(TranscriptRules.languages("Привет, hello") == Set(["ru", "en"]))
    #expect(TranscriptRules.languages("你好") == Set(["und"]))
}

@Test func routingKeepsRecognitionAndCleanupIndependent() {
    var prefs = Preferences()
    #expect(TranscriptRules.candidates(for: prefs).isEmpty)
    prefs.style = .clean
    #expect(TranscriptRules.candidates(for: prefs) == [.apple, .qwen])
    prefs.text = .apple
    prefs.fallbackToQwen = false
    #expect(TranscriptRules.candidates(for: prefs) == [.apple])
    prefs.text = .qwen
    #expect(TranscriptRules.candidates(for: prefs) == [.qwen])
    prefs.text = .none
    #expect(TranscriptRules.candidates(for: prefs).isEmpty)
    #expect(SpeechEngine.appleEnglish.model == nil)
    #expect(SpeechEngine.appleRussian.locale?.identifier == "ru-RU")
    #expect(SpeechEngine.whisper.model == .whisper)
}

@Test func cleanupRejectsUnrelatedDeletionAndChangedIdentifiers() {
    let original = "let SwiftUI deploy and let QA review PR_2"
    #expect(!TranscriptRules.accepts("Let SwiftUI deploy and QA review PR_2.", for: original))
    #expect(!TranscriptRules.accepts("Let Swiftui deploy and let QA review pr_2.", for: original))
    #expect(!TranscriptRules.accepts("Use git push force.", for: "Use git push --force."))
    #expect(!TranscriptRules.accepts("Transfer 5 dollars.", for: "Transfer -5 dollars."))
    #expect(!TranscriptRules.accepts("I need help.", for: "I need help helpdesk."))
}

@Test func boundedEditsKeepNumbersAndTechnicalSpelling() throws {
    let source = "ну эээ давай давай проверим этот pull request и um merge it tomorrow"
    let edit = try #require(CleanupEdit(source))
    #expect(edit.proposed == "Давай проверим этот pull request и merge it tomorrow.")
    #expect(edit.original == source)
    #expect(CleanupEdit("Uh, use SwiftUI and C++ in PR_42")?.proposed == "Use SwiftUI and C++ in PR_42.")
    #expect(CleanupEdit("I think I think проверь логи")?.proposed == "I think проверь логи.")
    #expect(CleanupEdit("please depl- deploy it")?.proposed == "Please deploy it.")
    #expect(CleanupEdit("run git push --force") == nil)
    #expect(CleanupEdit("do this and do that") == nil)
    #expect(CleanupEdit("hey. Hey.") == nil)
    #expect(CleanupEdit("um uh") == nil)
    #expect(CleanupEdit("API API 11 11") == nil)
    #expect(CleanupEdit("путь\num пример") == nil)
    #expect(CleanupEdit("um use -5")?.proposed == "Use -5.")
    #expect(try CleanupEdit.parseApproval(" YES\n"))
    #expect(try !CleanupEdit.parseApproval("no."))
    #expect(throws: CleanupEdit.Failure.invalidDecision) {
        try CleanupEdit.parseApproval("YES. Additional text")
    }
    let encoded = try #require(try edit.input().data(using: .utf8))
    let object = try JSONDecoder().decode([String: String].self, from: encoded)
    #expect(object["original"] == source)
    #expect(object["proposed"] == edit.proposed)
}

@Test func naturalPunctuatesHesitationsAndARepeatedOpeningWithoutRemovingWords() {
    let source = "ну эээ давай давай проверим этот pull request и um merge it tomorrow"
    let expected = "Ну, эээ, давай, давай проверим этот pull request и, um, merge it tomorrow."
    #expect(TranscriptRules.natural(source) == expected)
    #expect(TranscriptRules.natural(expected) == expected)
    #expect(TranscriptRules.natural("um are we ready?") == "Um, are we ready?")
    #expect(TranscriptRules.natural("SwiftUI uh use PR_42") == "SwiftUI, uh, use PR_42.")
    #expect(TranscriptRules.natural("check UM and API API") == "Check UM and API API.")
    #expect(TranscriptRules.natural("check that that changed") == "Check that that changed.")
    #expect(TranscriptRules.natural("check\nmy commit") == "Check\nmy commit.")
}

@Test func cleanupPreservesUnitsSpelledLikeHesitations() {
    for raw in ["5 мм", "около 12 мм толщиной", "10 um resolution", "5.2 мм и 10 um"] {
        #expect(CleanupEdit(raw) == nil)
    }
    #expect(CleanupEdit("ну 12 мм и 15 um")?.proposed == "12 мм и 15 um.")
    #expect(CleanupEdit("review issue 28 um today")?.proposed == "Review issue 28 today.")
    #expect(CleanupEdit("merge request 3 um завтра")?.proposed == "Merge request 3 завтра.")
    #expect(CleanupEdit("measure 3 um завтра") == nil)
    #expect(TranscriptRules.natural("около 12 мм толщиной") == "Около 12 мм толщиной.")
    #expect(TranscriptRules.natural("10 um resolution") == "10 um resolution.")
}
