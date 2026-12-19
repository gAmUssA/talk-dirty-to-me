import AppKit
import ApplicationServices
import Carbon.HIToolbox

extension FocusResult {
    static func checkingSecureInput(
        _ enabled: @escaping () -> Bool, inspect: (_ inputChanged: () -> Bool) -> Self
    ) -> Self {
        // Any process can enable Secure Event Input. Only Accessibility describes the focused control.
        let active = enabled()
        let result = inspect { enabled() != active }
        if case .secure = result { return .secure }
        guard enabled() == active else { return .unverifiedSecureInput(.signalChanged) }
        guard active else { return result }
        switch result {
        case .secure, .unverifiedSecureInput: return result
        case .unavailable(let issue): return .unverifiedSecureInput(.unavailable(issue))
        case .found(var editor):
            guard !editor.state.secure else { return .secure }
            guard editor.window != nil else { return .unverifiedSecureInput(.window) }
            guard !editor.state.customEditor, FieldState.textRole(editor.state.role) else {
                return .unverifiedSecureInput(.nonstandard)
            }
            guard editor.state.acceptsSelection else { return .unverifiedSecureInput(.unavailable(.selection)) }
            editor.secureInputActive = true
            return .found(editor)
        }
    }
}

extension EditorFocus where Element == AXUIElement {
    static func live(pid: pid_t, host: EditorProcess.Host = .editor) -> Self {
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
            read: ControlSnapshot.read, selection: EditorSelection.read, host: host,
            webClasses: { AXMetadata.read([kAXDOMClassListAttribute], from: $0)?.first as? [String] })
    }
}

@MainActor
final class ForegroundEditor {
    struct Focus {
        let owner: EditorProcess
        let element: AXUIElement?
    }

    private var prepared: NSRunningApplication?
    private let system = AXUIElementCreateSystemWide()

    func capture() -> FocusResult<AXUIElement> {
        .checkingSecureInput({ IsSecureEventInputEnabled() }, inspect: inspect)
    }

    private func inspect(_ inputChanged: () -> Bool) -> FocusResult<AXUIElement> {
        guard TextInsertionService.authorized else { return .unavailable(.accessibility) }
        // The timeout on the system element applies only to Accessibility calls from this process.
        guard AXUIElementSetMessagingTimeout(system, 0.10) == .success else { return .unavailable(.inaccessible) }
        guard let focus = systemFocus(), let process = NSRunningApplication(processIdentifier: focus.owner.pid),
            !process.isTerminated
        else { return .unavailable(.focus) }
        let pid = focus.owner.pid
        let app = AXUIElementCreateApplication(pid)
        let ready = prepare(process, app: app)
        let result = EditorFocus.live(pid: pid, host: focus.owner.host).resolve(
            pid: pid, application: app, system: system, systemFocus: focus.element)
        if case .secure = result { return .secure }
        guard !inputChanged() else { return .unverifiedSecureInput(.signalChanged) }
        guard !process.isTerminated, let current = systemFocus(), current.owner == focus.owner,
            current.element == focus.element
        else { return .unavailable(.changed) }
        guard TextInsertionService.authorized else { return .unavailable(.accessibility) }
        if case .unavailable(.focus) = result, !ready { return .unavailable(.inaccessible) }
        return result
    }

    private func systemFocus() -> Focus? {
        let names = [kAXFocusedUIElementAttribute, kAXFocusedApplicationAttribute]
        guard
            let values = AXMetadata.individually(
                names,
                read: { key, value in
                    AXUIElementCopyAttributeValue(system, key as CFString, &value)
                })
        else { return nil }
        let front = NSWorkspace.shared.frontmostApplication.map {
            EditorProcess(pid: $0.processIdentifier, bundleID: $0.bundleIdentifier)
        }
        return Self.resolve(front: front, values: values, ownPID: NSRunningApplication.current.processIdentifier)
    }

    static func resolve(front: EditorProcess?, values: [AnyObject], ownPID: pid_t) -> Focus? {
        guard values.count == 2 else { return nil }
        var links: [(element: AXUIElement, owner: EditorProcess)?] = []
        for value in values {
            if AXMetadata.absent(value) {
                links.append(nil)
                continue
            }
            guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
            let element = unsafeDowncast(value, to: AXUIElement.self)
            var pid: pid_t = 0
            guard AXUIElementGetPid(element, &pid) == .success,
                let process = NSRunningApplication(processIdentifier: pid), !process.isTerminated
            else { return nil }
            links.append((element, EditorProcess(pid: pid, bundleID: process.bundleIdentifier)))
        }
        guard
            let owner = EditorProcess.destination(
                front: front, focused: links[0]?.owner, application: links[1]?.owner, ownPID: ownPID)
        else { return nil }
        return Focus(owner: owner, element: links[0]?.element)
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
