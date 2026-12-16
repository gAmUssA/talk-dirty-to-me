#if STABLE_DISTRIBUTION
    import Foundation

    enum UpdateConfiguration {
        static let bundleID = "io.gamov.TalkDirtyToMe"
        static let releases = "https://github.com/gAmUssA/talk-dirty-to-me/releases"
        static let feed = releases + "/latest/download/appcast.xml"

        enum Failure: LocalizedError {
            case invalidKey
            case unexpectedSettings

            var errorDescription: String? {
                switch self {
                case .invalidKey: "Provide a base64-encoded 32-byte Sparkle public key."
                case .unexpectedSettings: "Restore the signed update settings for the stable app."
                }
            }
        }

        static func settings(publicKey: String) throws -> [String: Any] {
            guard let bytes = Data(base64Encoded: publicKey), bytes.count == 32, bytes.contains(where: { $0 != 0 }),
                bytes.base64EncodedString() == publicKey
            else { throw Failure.invalidKey }
            return [
                "SUFeedURL": feed,
                "SUPublicEDKey": publicKey,
                "SUEnableAutomaticChecks": false,
                "SUAutomaticallyUpdate": false,
                "SUAllowsAutomaticUpdates": false,
                "SUEnableSystemProfiling": false,
                "SUShowReleaseNotes": false,
                "SUVerifyUpdateBeforeExtraction": true,
                "SURequireSignedFeed": true,
                "SURequireFeedBundleIdentifier": true,
                "SUSignedFeedFailureExpirationInterval": 0,
                "SUAllowsKeyRotationBeforeExtraction": false,
                "SUAllowsPackageUpdates": false
            ]
        }

        static func publicKey(in info: [String: Any]) throws -> String? {
            let options = info.filter { $0.key.hasPrefix("SU") }
            guard !options.isEmpty else { return nil }
            guard info["CFBundleIdentifier"] as? String == bundleID,
                let key = options["SUPublicEDKey"] as? String,
                try NSDictionary(dictionary: options).isEqual(to: settings(publicKey: key))
            else { throw Failure.unexpectedSettings }
            return key
        }
    }
#endif
