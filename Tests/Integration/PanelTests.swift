import AppKit
import DictationKit
import Testing

@MainActor @Test func recordingPanelDoesNotTakeFocus() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let library = ModelLibrary(location: ModelLocation(base: root))
    defer {
        do { try FileManager.default.removeItem(at: root) } catch { Issue.record(error) }
    }
    let coordinator = DictationCoordinator(library: library)
    let application = NSApplication.shared
    let originalKeyWindow = application.keyWindow
    let panel = RecordingPanel(coordinator: coordinator)
    #expect(!panel.canBecomeKey)
    #expect(!panel.canBecomeMain)
    #expect(panel.styleMask.contains(.nonactivatingPanel))
    let states: [Feedback.Display] = [.preparing, .recording, .processing, .message("Ready"), .copy("Copy text")]
    for display in states {
        coordinator.feedback.present(display)
        if display == .recording {
            for index in 0..<Feedback.barCount {
                coordinator.feedback.update(level: Float(index % 6) / 8, elapsed: 7)
            }
        }
        panel.show(display)
        if display == .recording {
            let host = try #require(panel.contentView)
            try capture(host, name: "Recording")
        }
        #expect(panel.isVisible)
        #expect(!panel.isKeyWindow)
        #expect(application.keyWindow == originalKeyWindow)
    }
    #expect(Feedback.Display.hidden.announcement == nil)
    #expect(Feedback.Display.preparing.announcement == nil)
    #expect(Feedback.Display.recording.announcement?.contains("Escape") == true)
    #expect(Feedback.Display.processing.announcement == "Transcribing.")
    #expect(Feedback.Display.copy("Check the field.").announcement?.contains("Copy or Discard") == true)
    panel.show(.hidden)
    #expect(!panel.isVisible)
    try coordinator.close()
}
