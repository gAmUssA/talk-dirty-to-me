import Carbon.HIToolbox
import DictationKit
import Foundation

@MainActor
enum KeyboardInput {
    static func currentLanguage() -> SpeechLanguage? {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return nil }
        return language(of: source)
    }

    static func language(of source: TISInputSource) -> SpeechLanguage? {
        // Only the first tag identifies the intended language. Others can share the same keys.
        guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { return nil }
        return withExtendedLifetime(source) {
            let tags = Unmanaged<CFArray>.fromOpaque(raw).takeUnretainedValue() as? [String]
            return SpeechLanguage.keyboardLanguage(primaryTag: tags?.first)
        }
    }
}
