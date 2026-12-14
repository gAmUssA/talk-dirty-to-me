import AVFoundation
import DictationKit
import Foundation

enum Fixtures {
    private static let english = [
        "review the pull request", "check the logs", "deploy the service", "please send the report",
        "fix the build", "update the dashboard", "restart the server", "read the documentation",
        "test the new release", "check the calendar", "open the settings", "join the meeting",
        "share the screen", "run the tests", "write a short note", "save the file",
        "record the demo", "follow the instructions", "check the microphone", "review the code"
    ]
    private static let russian = [
        "сегодня после обеда", "сейчас пожалуйста", "завтра утром", "перед нашей встречей",
        "в начале недели", "давай попробуем", "сегодня вечером", "как можно скорее",
        "ещё один раз", "через пять минут", "пока есть время", "после перерыва",
        "перед началом работы", "давай вместе", "сначала нужно", "завтра в офисе",
        "после звонка", "в свободное время", "по дороге домой", "пожалуйста не забудь"
    ]

    static func disfluent(_ phrase: String, language: Corpus.Language, alternate: Bool) -> String {
        if alternate, let word = phrase.split(separator: " ").first {
            return "\(word) \(phrase)"
        }
        return (language == .russian ? "ну " : "um ") + phrase
    }

    private static func render(
        _ phrases: [String], language: Corpus.Language,
        in folder: URL, filled: Bool
    ) throws -> [[Float]] {
        try phrases.enumerated().map { index, phrase in
            let input =
                filled ? disfluent(phrase, language: language, alternate: index.isMultiple(of: 2)) : phrase
            return try speak(input, voice: language == .russian ? "Milena" : "Samantha", in: folder)
        }
    }

    static func make(in folder: URL, gapMS: Int, filled: Bool = false) throws {
        guard (0...500).contains(gapMS) else { throw BenchError.usage }
        let fileManager = FileManager.default
        guard !fileManager.fileExists(atPath: folder.path) else { throw BenchError.corpus }
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: false)
        let englishAudio = try render(english, language: .english, in: folder, filled: filled)
        let russianAudio = try render(russian, language: .russian, in: folder, filled: filled)
        var samples: [Corpus.Sample] = []
        func add(
            _ audio: [Float], _ language: Corpus.Language, _ reference: String, terms: [String] = []
        ) throws {
            let name = String(format: "%03d.caf", samples.count + 1)
            let length = 5 * AudioClip.sampleRate
            guard audio.count <= length else { throw DictationError.tooLong }
            let buffer = try AudioIO.buffer(audio + Array(repeating: 0, count: length - audio.count))
            let file = try AVAudioFile(
                forWriting: folder.appendingPathComponent(name), settings: buffer.format.settings)
            try file.write(from: buffer)
            file.close()
            samples.append(.init(file: name, language: language, reference: reference, switched: terms))
        }
        for index in english.indices {
            try add(englishAudio[index], .english, english[index])
            try add(russianAudio[index], .russian, russian[index])
            for step in 0..<3 {
                let pair = (index + step * 7) % english.count
                let gap = [Float](repeating: 0, count: gapMS * 16)
                if (index + step).isMultiple(of: 2) {
                    try add(
                        russianAudio[index] + gap + englishAudio[pair], .mixed,
                        russian[index] + " " + english[pair],
                        terms: [english[pair]])
                } else {
                    try add(
                        englishAudio[pair] + gap + russianAudio[index], .mixed,
                        english[pair] + " " + russian[index],
                        terms: [russian[index]])
                }
            }
        }
        let corpus = Corpus(synthetic: true, samples: samples)
        guard corpus.validate() else { throw BenchError.corpus }
        let manifest = folder.appendingPathComponent("manifest.json")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(corpus).write(to: manifest, options: .atomic)
        print(manifest.path)
    }

    private static func speak(_ phrase: String, voice: String, in folder: URL) throws -> [Float] {
        let url = folder.appendingPathComponent("speech.aiff")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
        process.arguments = ["-v", voice, "-r", "195", "-o", url.path, phrase]
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw DictationError.invalidAudio }
        let samples = try AudioIO.read(url).samples
        try FileManager.default.removeItem(at: url)
        guard let last = samples.lastIndex(where: { abs($0) > 0.001 }) else { throw DictationError.silence }
        return Array(samples.prefix(last + 1))
    }
}
