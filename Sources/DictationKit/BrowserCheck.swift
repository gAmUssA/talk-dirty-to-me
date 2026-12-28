import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
struct BrowserCheck {
    typealias Reading = (focus: FocusResult<AXUIElement>, browser: BrowserCheck?)

    let pid: pid_t
    let window: AXUIElement
    let isCurrent: () -> Bool
    let secureInput: () -> Bool
    let wait: (BrowserNotifications) async -> EditorIssue?

    func contains(_ editor: FocusedEditor<AXUIElement>) -> Bool {
        editor.state.pid == pid && editor.window == window
    }

    // Count navigation gestures without reading keys or coordinates. A toggle shortcut can still be released.
    nonisolated static func inputCounts() -> [UInt32] {
        let events: [CGEventType] = [
            .keyDown, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp, .scrollWheel
        ]
        return events.map { CGEventSource.counterForEventType(.combinedSessionState, eventType: $0) }
    }

    static func supports(_ bundleID: String?) -> Bool {
        switch bundleID {
        case "com.google.Chrome", "com.google.Chrome.beta", "com.google.Chrome.canary",
            "org.chromium.Chromium", "com.brave.Browser", "com.microsoft.edgemac",
            "company.thebrowser.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
            "com.anthropic.claudefordesktop", "com.microsoft.VSCode", "com.anysphere.sand":
            true
        default: false
        }
    }

    static func missingControl(
        process: NSRunningApplication, app: AXUIElement, systemFocus: AXUIElement?
    ) -> Self? {
        let pid = process.processIdentifier
        let launch = process.launchDate
        func current() -> Bool {
            sameLaunch(process, pid: pid, date: launch, front: NSWorkspace.shared.frontmostApplication)
        }
        guard supports(process.bundleIdentifier), !IsSecureEventInputEnabled(), current() else { return nil }
        let reader = EditorFocus.live(pid: pid)
        guard let window = reader.emptyWindow(application: app, systemFocus: systemFocus) else { return nil }
        return Self(
            pid: pid, window: window,
            isCurrent: {
                guard TextInsertionService.authorized, current(),
                    case .reported(window) = reader.link(app, kAXFocusedWindowAttribute)
                else { return false }
                return true
            },
            secureInput: { IsSecureEventInputEnabled() },
            wait: { await $0.wait(pid: pid, app: app) })
    }

    static func sameLaunch(
        _ process: NSRunningApplication, pid: pid_t, date: Date?, front: NSRunningApplication?
    ) -> Bool {
        // Direct launches lack a Launch Services date. Compare the running applications even when both dates exist.
        guard let front, front == process, !process.isTerminated, !front.isTerminated else { return false }
        return pid > 0 && front.processIdentifier == pid && front.launchDate == date
    }
}

extension EditorFocus {
    func emptyWindow(application: Element, systemFocus: Element?) -> Element? {
        guard case .reported(let window?) = link(application, kAXFocusedWindowAttribute),
            window != application, belongsToApp(window),
            let metadata = read(window), metadata.role == kAXWindowRole, !metadata.secure
        else { return nil }
        func empty(_ focus: Element?) -> Bool { focus == nil || focus == application || focus == window }
        guard empty(systemFocus),
            case .reported(let appFocus) = link(application, kAXFocusedUIElementAttribute), empty(appFocus),
            case .reported(let windowFocus) = link(window, kAXFocusedUIElementAttribute), empty(windowFocus)
        else { return nil }
        return window
    }
}

@MainActor
final class BrowserNotifications {
    private let events = AsyncStream<Void>.makeStream(bufferingPolicy: .bufferingOldest(1))
    private var source: AXObserver?
    private var activation: NSObjectProtocol?
    private let deadline: ContinuousClock.Instant
    private(set) var field: AXUIElement?
    private(set) var changed = false

    init(deadline: ContinuousClock.Instant = .now.advanced(by: .milliseconds(300))) {
        self.deadline = deadline
    }

    func receive(_ element: AXUIElement?) {
        // Chromium can announce a group and then another editor when switching tabs in the same window.
        if let element, field == nil, .now <= deadline {
            field = element
        } else {
            changed = true
        }
        events.continuation.yield()
    }

    func wait(pid: pid_t, app: AXUIElement) async -> EditorIssue? {
        source = observe(pid: pid, app: app)
        let center = NSWorkspace.shared.notificationCenter
        activation = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.receive(nil) } }
        let timer = Task {
            try await Task.sleep(until: deadline, clock: .continuous)
            events.continuation.yield()
        }
        defer { timer.cancel() }
        // A role query can wake a renderer. Unsupported notifications still get the single timed reread.
        guard ForegroundEditor.prepareChrome(app: app, focus: nil) else { return .inaccessible }
        for await _ in events.stream { return nil }
        return .changed
    }

    func stop() {
        if let activation { NSWorkspace.shared.notificationCenter.removeObserver(activation) }
        if let source {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(source), .commonModes)
        }
        events.continuation.finish()
    }

    private func observe(pid: pid_t, app: AXUIElement) -> AXObserver? {
        var observer: AXObserver?
        let status = AXObserverCreate(
            pid,
            { _, element, name, pointer in
                guard let pointer else { return }
                let listener = Unmanaged<BrowserNotifications>.fromOpaque(pointer).takeUnretainedValue()
                // The observer source is installed exclusively on the main run loop.
                MainActor.assumeIsolated {
                    listener.receive(name as String == kAXFocusedUIElementChangedNotification ? element : nil)
                }
            }, &observer)
        guard status == .success, let observer else { return nil }
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let keys = [kAXFocusedWindowChangedNotification, kAXFocusedUIElementChangedNotification]
        let subscribed = keys.filter {
            AXObserverAddNotification(observer, app, $0 as CFString, pointer) == .success
        }
        guard subscribed.count == keys.count else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }
}
