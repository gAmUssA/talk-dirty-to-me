import DictationKit
import Foundation

@main
struct ModelTool {
    enum Usage: LocalizedError {
        case invalid
        var errorDescription: String? {
            """
            Usage: model-tool location FOLDER | list | install MODEL... | verify MODEL...
            Models: \(ModelID.allCases.map(\.rawValue).joined(separator: ", "))
            """
        }
    }

    static func main() async {
        do {
            try await run(Array(CommandLine.arguments.dropFirst()))
        } catch {
            FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            exit(EXIT_FAILURE)
        }
    }

    static func run(_ args: [String]) async throws {
        let location = ModelLocation()
        if args.first == "location", args.count == 2 {
            print(try location.select(URL(fileURLWithPath: args[1])).path)
            return
        }
        let manager = try ModelManager(store: ModelStore(root: location.load(), catalog: ModelCatalog()))
        if args == ["list"] {
            print(manager.store.root.path)
            for model in ModelID.allCases {
                print(
                    model.rawValue, manager.store.catalog.bytes(model),
                    manager.store.availability(model).rawValue)
            }
            return
        }
        guard let action = args.first, ["install", "verify"].contains(action), args.count >= 2 else {
            throw Usage.invalid
        }
        let models = try args.dropFirst().map { name in
            guard let id = ModelID(rawValue: name) else { throw Usage.invalid }
            return id
        }
        for model in models {
            if action == "install" {
                try await manager.install(model)
            }
            let url = try manager.store.verifiedDirectory(model)
            print(model.rawValue, "verified", url.path)
        }
    }
}
