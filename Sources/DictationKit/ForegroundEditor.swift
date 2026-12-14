import AppKit
import ApplicationServices
import Carbon.HIToolbox

extension EditorFocus where Element == AXUIElement {
    static func live(pid: pid_t) -> Self {
        Self(
            belongsToApp: { element in
                var owner: pid_t = 0
                return AXUIElementGetPid(element, &owner) == .success && owner == pid
            },
            link: { element, key in
                var result: CFTypeRef?
                guard AXUIElementCopyAttributeValue(element, key as CFString, &result) == .success,
                    let result, CFGetTypeID(result) == AXUIElementGetTypeID()
                else { return nil }
                return unsafeDowncast(result, to: AXUIElement.self)
            },
            read: ControlSnapshot.read, selection: EditorSelection.read)
    }
}

@MainActor
final class ForegroundEditor {
    private var prepared: NSRunningApplication?
    private let system = AXUIElementCreateSystemWide()

    func capture() -> FocusResult<AXUIElement> {
        guard !IsSecureEventInputEnabled() else { return .secure }
        guard TextInsertionService.authorized else { return .unavailable(.accessibility) }
        guard let front = NSWorkspace.shared.frontmostApplication, front != .current, !front.isTerminated else {
            return .unavailable(.focus)
        }
        let pid = front.processIdentifier
        let app = AXUIElementCreateApplication(pid)
        // The timeout on the system element applies only to Accessibility calls from this process.
        guard AXUIElementSetMessagingTimeout(system, 0.10) == .success else { return .unavailable(.inaccessible) }
        let ready = prepare(front, app: app)
        let result = EditorFocus.live(pid: pid).resolve(
            pid: pid, application: app, system: system)
        if case .secure = result { return .secure }
        guard !IsSecureEventInputEnabled() else { return .secure }
        guard !front.isTerminated, NSWorkspace.shared.frontmostApplication == front else {
            return .unavailable(.changed)
        }
        if case .unavailable(.focus) = result, !ready { return .unavailable(.inaccessible) }
        return result
    }

    private func prepare(_ process: NSRunningApplication, app: AXUIElement) -> Bool {
        if prepared == process { return true }
        guard let url = process.bundleURL, Self.containsElectron(url) else { return true }
        // Electron may initially expose just a window. Ask this process to expose its renderer controls.
        let result = AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        guard result == .success else { return false }
        prepared = process
        return true
    }

    static func containsElectron(_ bundle: URL) -> Bool {
        let framework = bundle.appending(path: "Contents/Frameworks/Electron Framework.framework")
        var directory: ObjCBool = false
        return FileManager.default.fileExists(atPath: framework.path, isDirectory: &directory)
            && directory.boolValue
    }
}
