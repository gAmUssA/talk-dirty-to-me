// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DictationKit",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "DictationKit", targets: ["DictationKit"]),
        .executable(name: "model-tool", targets: ["ModelTool"])
    ],
    targets: [
        .target(name: "DictationKit", exclude: ["STATE.md"], resources: [.copy("Models.json")]),
        .executableTarget(name: "ModelTool", dependencies: ["DictationKit"]),
        .testTarget(name: "DictationKitTests", dependencies: ["DictationKit"])
    ],
    swiftLanguageModes: [.v6]
)
