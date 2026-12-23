import AppKit
import ApplicationServices
import Carbon.HIToolbox

extension FocusResult {
    func confirmsFocus(from first: Element?, to last: Element?) -> Bool {
        if first == last { return true }
        // The renderer can publish the very control the app already identified during inspection.
        guard let editor = identified, let window = editor.window,
            editor.state.host != .terminal, editor.state.host != .spotlight
        else { return false }
        return (first == nil || first == window) && last == editor.element
    }

    static func checkingSecureInput(
        _ enabled: @escaping () -> Bool, inspect: (_ inputChanged: () -> Bool) -> Self
    ) -> Self {
        // Any process can enable Secure Event Input. Only Accessibility describes the focused control.
        let active = enabled()
        let result = inspect { enabled() != active }
        if case .secure = result { return .secure }
        guard enabled() == active else { return .unverifiedSecureInput(.signalChanged) }
        return active ? result.requiringStandardEditor() : result
    }

    private func requiringStandardEditor() -> Self {
        switch self {
        case .secure, .unverifiedSecureInput: return self
        case .awaitingCaret: return .unverifiedSecureInput(.unavailable(.selection))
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
                let status = AXUIElementCopyAttributeValue(element, key as CFString, &result)
                if status == .noValue || status == .attributeUnsupported { return .reported(nil) }
                guard status == .success, let result, CFGetTypeID(result) == AXUIElementGetTypeID() else {
                    return .failed
                }
                return .reported(unsafeDowncast(result, to: AXUIElement.self))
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
        .checkingSecureInput({ IsSecureEventInputEnabled() }, inspect: { inspect($0, missing: nil) })
    }

    func check() -> BrowserCheck.Reading {
        var browser: BrowserCheck?
        let focus = FocusResult<AXUIElement>.checkingSecureInput(
            { IsSecureEventInputEnabled() }, inspect: { changed in inspect(changed) { browser = $0 } })
        return (focus, browser)
    }

    private func inspect(
        _ inputChanged: () -> Bool, missing: ((BrowserCheck?) -> Void)?
    ) -> FocusResult<AXUIElement> {
        guard TextInsertionService.authorized else { return .unavailable(.accessibility) }
        // The timeout on the system element applies only to Accessibility calls from this process.
        guard AXUIElementSetMessagingTimeout(system, 0.10) == .success else { return .unavailable(.inaccessible) }
        guard let focus = systemFocus(recoverBusyRead: true),
            let process = NSRunningApplication(processIdentifier: focus.owner.pid),
            !process.isTerminated
        else { return .unavailable(.focus) }
        let pid = focus.owner.pid
        let app = AXUIElementCreateApplication(pid)
        let ready = prepare(process, app: app, focus: focus.element)
        let result = EditorFocus.live(pid: pid, host: focus.owner.host).resolve(
            pid: pid, application: app, system: system, systemFocus: focus.element)
        if case .secure = result { return .secure }
        guard !inputChanged() else { return .unverifiedSecureInput(.signalChanged) }
        guard !process.isTerminated, let current = systemFocus(), current.owner == focus.owner,
            result.confirmsFocus(from: focus.element, to: current.element)
        else { return .unavailable(.changed) }
        guard TextInsertionService.authorized else { return .unavailable(.accessibility) }
        if case .unavailable(.focus) = result {
            guard ready else { return .unavailable(.inaccessible) }
            missing?(.missingControl(process: process, app: app, systemFocus: current.element))
        }
        return result
    }

    private func systemFocus(recoverBusyRead: Bool = false) -> Focus? {
        let front = NSWorkspace.shared.frontmostApplication
        let ownPID = NSRunningApplication.current.processIdentifier
        return Self.readFocus(
            front: front, ownPID: ownPID, recoverBusyRead: recoverBusyRead,
            stillFront: { NSWorkspace.shared.frontmostApplication == front },
            read: { key, value in AXUIElementCopyAttributeValue(self.system, key as CFString, &value) })
    }

    static func readFocus(
        front: NSRunningApplication?, ownPID: pid_t, recoverBusyRead: Bool,
        stillFront: () -> Bool, read: (String, inout CFTypeRef?) -> AXError
    ) -> Focus? {
        let names = [kAXFocusedUIElementAttribute, kAXFocusedApplicationAttribute]
        var retried = false
        let values = AXMetadata.individually(names) { key, value in
            let status = read(key, &value)
            guard status == .cannotComplete, recoverBusyRead, !retried,
                let front, !front.isTerminated, front.processIdentifier != ownPID, stillFront()
            else { return status }
            // A failed query is not an omitted attribute. Require a positive reply on the one retry.
            retried = true
            value = nil
            return read(key, &value) == .success ? .success : .cannotComplete
        }
        guard let values, stillFront() else { return nil }
        let owner = front.map { EditorProcess(pid: $0.processIdentifier, bundleID: $0.bundleIdentifier) }
        let focus = resolve(front: owner, values: values, ownPID: ownPID)
        if retried {
            guard let focus, focus.owner == owner, let field = focus.element else { return nil }
            let app = AXUIElementCreateApplication(focus.owner.pid)
            guard field != app, CFEqual(app, values[1]) else { return nil }
        }
        return focus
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

    static func prepareChrome(app: AXUIElement, focus: AXUIElement?) -> Bool {
        guard focus == nil || focus == app else { return true }
        // A role request can wake Chromium's accessibility tree. It conveys no editing permission.
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(app, kAXRoleAttribute as CFString, &value) == .success
            && value as? String == kAXApplicationRole
    }

    private func prepare(_ process: NSRunningApplication, app: AXUIElement, focus: AXUIElement?) -> Bool {
        if process.bundleIdentifier == "com.google.Chrome" { return Self.prepareChrome(app: app, focus: focus) }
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
