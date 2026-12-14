import AppKit
import DictationKit

enum FeedbackProbe {
    enum Failure: LocalizedError {
        case display, focus

        var errorDescription: String? {
            switch self {
            case .display: "The recording panel did not appear. Run in an interactive Mac session."
            case .focus: "The key window or foreground application changed during the measurement."
            }
        }
    }

    @MainActor static func run() throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer {
            do { try FileManager.default.removeItem(at: root) } catch {
                FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
            }
        }
        let coordinator = DictationCoordinator(library: ModelLibrary(location: ModelLocation(base: root)))
        let panel = RecordingPanel(coordinator: coordinator) {
            coordinator.preferences.openPrivacy("Accessibility")
        }
        let window = app.keyWindow
        let foreground = NSWorkspace.shared.frontmostApplication?.processIdentifier
        guard let foreground else { throw Failure.display }
        let start = ContinuousClock.now
        coordinator.feedback.present(.preparing)
        panel.show(.preparing)
        let duration = start.duration(to: .now).components
        let elapsed = Double(duration.seconds) * 1000 + Double(duration.attoseconds) / 1e15
        guard panel.isVisible else { throw Failure.display }
        guard !panel.isKeyWindow, app.keyWindow == window,
            foreground == NSWorkspace.shared.frontmostApplication?.processIdentifier
        else { throw Failure.focus }
        panel.show(.hidden)
        try coordinator.close()
        let result: [String: Any] = ["schema_version": 1, "panelMS": elapsed, "focusPreserved": true]
        let data = try JSONSerialization.data(withJSONObject: result, options: [.sortedKeys])
        try FileHandle.standardOutput.write(contentsOf: data + Data([10]))
    }
}
