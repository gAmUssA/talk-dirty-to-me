import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
struct BrowserCheck {
    typealias Reading = (focus: FocusResult<AXUIElement>, browser: BrowserCheck?)

    let pid: pid_t
    let window: AXUIElement
    let isCurrent: () -> Bool
    let wait: () async -> EditorIssue?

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
            wait: { await BrowserNotifications.wait(pid: pid, app: app) })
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

private final class BrowserNotifications: Sendable {
    let events = AsyncStream<Bool>.makeStream(bufferingPolicy: .bufferingOldest(1))

    @MainActor static func wait(pid: pid_t, app: AXUIElement) async -> EditorIssue? {
        let listener = BrowserNotifications()
        let source = listener.observe(pid: pid, app: app)
        let center = NSWorkspace.shared.notificationCenter
        let activation = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { _ in listener.events.continuation.yield(false) }
        let timer = Task {
            try await Task.sleep(for: .milliseconds(300))
            listener.events.continuation.yield(true)
        }
        defer {
            timer.cancel()
            center.removeObserver(activation)
            if let source {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(source), .commonModes)
            }
            listener.events.continuation.finish()
        }
        // A role query can wake a renderer. Unsupported notifications still get the single timed reread.
        guard ForegroundEditor.prepareChrome(app: app, focus: nil) else { return .inaccessible }
        for await permitted in listener.events.stream { return permitted ? nil : .changed }
        return .changed
    }

    @MainActor private func observe(pid: pid_t, app: AXUIElement) -> AXObserver? {
        var observer: AXObserver?
        let status = AXObserverCreate(
            pid,
            { _, _, name, pointer in
                guard let pointer else { return }
                let listener = Unmanaged<BrowserNotifications>.fromOpaque(pointer).takeUnretainedValue()
                listener.events.continuation.yield(name as String == kAXFocusedUIElementChangedNotification)
            }, &observer)
        guard status == .success, let observer else { return nil }
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        let keys = [kAXFocusedWindowChangedNotification, kAXFocusedUIElementChangedNotification]
        let subscribed = keys.filter {
            AXObserverAddNotification(observer, app, $0 as CFString, pointer) == .success
        }
        guard !subscribed.isEmpty else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }
}
