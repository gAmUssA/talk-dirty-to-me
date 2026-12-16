// Prepare and check the stable app's Info.plist and Sparkle RSS. See docs/RELEASING.md.
// SPARKLE_PUBLIC_ED_KEY is public. Print JSON on success or a diagnostic and exit 1.
import CryptoKit
import Foundation

private struct ReleaseError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

private struct ReleaseFeed {
    let key: Curve25519.Signing.PublicKey

    init(pin: String) throws {
        _ = try UpdateConfiguration.settings(publicKey: pin)
        guard let data = Data(base64Encoded: pin) else { throw UpdateConfiguration.Failure.invalidKey }
        key = try Curve25519.Signing.PublicKey(rawRepresentation: data)
    }

    func verify(_ data: Data, signature: String) throws {
        guard let bytes = Data(base64Encoded: signature), bytes.count == 64,
            bytes.base64EncodedString() == signature,
            key.isValidSignature(bytes, for: data)
        else { throw ReleaseError("Invalid Sparkle signature. Check the public key and artifact bytes.") }
    }

    func appcast(image: URL, version: String, build: String, signature: String) throws -> Data {
        guard version.wholeMatch(of: /[0-9]+\.[0-9]+\.[0-9]+/) != nil,
            build.wholeMatch(of: /[1-9][0-9]{0,8}/) != nil,
            image.lastPathComponent == "TalkDirtyToMe-\(version)-arm64.dmg"
        else { throw ReleaseError("Check the release version, build and DMG filename.") }
        let bytes = try Data(contentsOf: image, options: .mappedIfSafe)
        guard !bytes.isEmpty else { throw ReleaseError("Cannot sign an empty disk image.") }
        try verify(bytes, signature: signature)
        let url = "\(UpdateConfiguration.releases)/download/v\(version)/\(image.lastPathComponent)"
        let xml = """
            <?xml version="1.0" encoding="utf-8"?>
            <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
              <channel>
                <title>Talk Dirty to Me</title>
                <sparkle:bundleIdentifier>\(UpdateConfiguration.bundleID)</sparkle:bundleIdentifier>
                <item>
                  <title>Talk Dirty to Me \(version)</title>
                  <sparkle:version>\(build)</sparkle:version>
                  <sparkle:shortVersionString>\(version)</sparkle:shortVersionString>
                  <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
                  <enclosure url="\(url)" type="application/octet-stream"
                    length="\(bytes.count)" sparkle:edSignature="\(signature)" />
                </item>
              </channel>
            </rss>

            """
        return Data(xml.utf8)
    }

    func authenticatedXML(_ file: URL) throws -> (Data, XMLDocument) {
        let raw = try String(contentsOf: file, encoding: .utf8)
        let parts = raw.components(separatedBy: "<!-- sparkle-signatures:\n")
        guard parts.count == 2 else { throw ReleaseError("Expected one signed Sparkle feed.") }
        let body = Data(parts[0].utf8)
        let lines = parts[1].components(separatedBy: "\n")
        guard lines.count == 4, lines[0].hasPrefix("edSignature: "), lines[1] == "length: \(body.count)",
            lines[2] == "-->", lines[3].isEmpty
        else { throw ReleaseError("Malformed Sparkle feed signature or length.") }
        try verify(body, signature: String(lines[0].dropFirst("edSignature: ".count)))
        let document = try XMLDocument(data: body, options: .nodeLoadExternalEntitiesNever)
        guard
            try document.nodes(forXPath: "/rss/channel/sparkle:bundleIdentifier").first?.stringValue
                == UpdateConfiguration.bundleID
        else { throw ReleaseError("The signed feed belongs to a different app.") }
        return (body, document)
    }

    func verifyFeed(image: URL, version: String, build: String, file: URL) throws {
        let (body, document) = try authenticatedXML(file)
        let enclosure = try document.nodes(forXPath: "/rss/channel/item/enclosure/@sparkle:edSignature")
        guard let signature = enclosure.first?.stringValue,
            try appcast(image: image, version: version, build: build, signature: signature) == body
        else { throw ReleaseError("The feed does not describe the exact release.") }
    }

    func verifyPrevious(file: URL, build: String) throws {
        let (_, document) = try authenticatedXML(file)
        let versions = try document.nodes(forXPath: "/rss/channel/item/sparkle:version")
        guard versions.count == 1, let old = versions.first?.stringValue, let previous = Int(old),
            let next = Int(build), previous > 0, next > previous
        else { throw ReleaseError("The next build must be newer than the last signed update.") }
    }
}

@main
private enum ReleaseTool {
    static func plist(_ file: URL, pin: String, configure: Bool) throws {
        let data = try Data(contentsOf: file)
        var format = PropertyListSerialization.PropertyListFormat.binary
        guard var info = try PropertyListSerialization.propertyList(from: data, format: &format) as? [String: Any],
            info["CFBundleIdentifier"] as? String == UpdateConfiguration.bundleID
        else { throw ReleaseError("Expected the stable app Info.plist.") }
        let current = try UpdateConfiguration.publicKey(in: info) ?? ""
        if configure, current.isEmpty, !pin.isEmpty {
            let settings = try UpdateConfiguration.settings(publicKey: pin)
            info.merge(settings) { _, new in new }
            let updated = try PropertyListSerialization.data(fromPropertyList: info, format: format, options: 0)
            try updated.write(to: file, options: .atomic)
            try plist(file, pin: pin, configure: false)
        } else if current != pin {
            throw ReleaseError("The app's Sparkle public key differs from the release configuration.")
        }
    }

    static func run(_ args: [String]) throws {
        let pin = ProcessInfo.processInfo.environment["SPARKLE_PUBLIC_ED_KEY"] ?? ""
        guard args.count >= 3 else { throw ReleaseError("Expected an update command and input file.") }
        let input = URL(fileURLWithPath: args[2])
        switch (args[1], args.count) {
        case ("configure", 3), ("verify-plist", 3):
            try plist(input, pin: pin, configure: args[1] == "configure")
        case ("prove", 4):
            try ReleaseFeed(pin: pin).verify(Data(contentsOf: input), signature: args[3])
        case ("write", 7):
            let feed = try ReleaseFeed(pin: pin)
            let body = try feed.appcast(image: input, version: args[3], build: args[4], signature: args[5])
            try body.write(to: URL(fileURLWithPath: args[6]), options: .withoutOverwriting)
        case ("verify", 6):
            try ReleaseFeed(pin: pin).verifyFeed(
                image: input, version: args[3], build: args[4], file: URL(fileURLWithPath: args[5]))
        case ("previous", 4):
            try ReleaseFeed(pin: pin).verifyPrevious(file: input, build: args[3])
        default:
            throw ReleaseError("Check the release feed command and arguments.")
        }
    }

    static func main() {
        do {
            try run(CommandLine.arguments)
            print(#"{"verified":true}"#)
        } catch {
            FileHandle.standardError.write(Data("Update check failed. \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
