import DictationKit
import Foundation

@main
struct Bench {
    static func main() async {
        GigaAMRecognizer.disableLogging()
        do {
            try await run(Array(CommandLine.arguments.dropFirst()))
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(EXIT_FAILURE)
        }
    }

    static func run(_ args: [String]) async throws {
        if args == ["feedback"] {
            try await MainActor.run { try FeedbackProbe.run() }
            return
        }
        let store = try ModelStore(root: ModelLocation().load(), catalog: ModelCatalog())
        if args == ["status"] {
            for engine in SpeechEngine.allCases {
                if let model = engine.model {
                    print(engine.rawValue, store.availability(model).rawValue)
                } else {
                    print(engine.rawValue, await AppleEngines.speechStatus(engine).rawValue)
                }
            }
            print("apple", AppleEngines.intelligence.rawValue)
            print("apple.en", AppleEngines.supports("Hello"), "apple.ru", AppleEngines.supports("Привет"))
            print("qwen", store.availability(.cleanup).rawValue)
            return
        }
        if args.count == 2, args[0] == "install-apple" {
            guard let engine = SpeechEngine(rawValue: args[1]), engine.locale != nil else { throw BenchError.usage }
            try await AppleEngines.install(engine)
            print(engine.rawValue, await AppleEngines.speechStatus(engine).rawValue)
            return
        }
        if (2...3).contains(args.count), ["fixtures", "disfluencies"].contains(args[0]) {
            guard let gap = Int(args.count == 3 ? args[2] : "100") else { throw BenchError.usage }
            try Fixtures.make(
                in: URL(fileURLWithPath: args[1], isDirectory: true), gapMS: gap,
                filled: args[0] == "disfluencies")
            return
        }
        if args.count == 3, args[0] == "transcribe", let engine = SpeechEngine(rawValue: args[1]) {
            let engines = LocalEngines(store: store)
            let clip = try AudioIO.read(URL(fileURLWithPath: args[2]))
            let text = try await engines.transcribe(clip, using: engine)
            print(text)
            return
        }
        let options = try Options(arguments: args)
        let summary = try await Measure(options: options, store: store).run()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try FileHandle.standardOutput.write(contentsOf: encoder.encode(summary) + Data([10]))
    }
}
