import DictationKit
import Foundation

struct EditorReview: Equatable, Identifiable {
    enum CopyState { case ready, copied, failed }

    let id = UUID()
    let diagnostic: EditorDiagnostic
    let localEditor: String?
    let report: String
    var expanded = false
    var copyState = CopyState.ready

    init(_ diagnostic: EditorDiagnostic, application: String? = nil) {
        self.diagnostic = diagnostic
        if case .ready(let field, _, _, _) = diagnostic {
            localEditor = [application, field.label].compactMap { $0 }.joined(separator: " · ")
        } else {
            localEditor = nil
        }
        report = EditorReport.text(for: diagnostic)
    }

    var needsAccess: Bool {
        diagnostic == .unavailable(.accessibility) || diagnostic == .unverified(.unavailable(.accessibility))
    }

    var offersPrivacy: Bool {
        if case .ready(_, .copy, _, _) = diagnostic { return true }
        return needsAccess
    }

    var title: String {
        switch diagnostic {
        case .ready(_, let method, _, _): method.label
        case .unavailable(let issue): issue.reason
        case .protectedField: "Protected field"
        case .unverified: "Recording blocked by Secure Input"
        }
    }

    var guidance: String {
        switch diagnostic {
        case .ready(_, .insert, _, _):
            "Dictation will try to type at this cursor. Keep the same field focused while you speak."
        case .ready(.terminal, .paste, _, _):
            "Dictation pastes one line. Review it before pressing Return. Never dictate a password."
        case .ready(_, .paste, _, _):
            "Dictation will try one paste, then restore the clipboard unless you’ve copied something else."
        case .ready(_, .copy, _, _):
            "Temporary paste is off. Turn it on in Privacy or choose Copy after dictating."
        case .unavailable(let issue):
            issue.guidance + " You can still copy a dictation."
        case .protectedField:
            "Recording is blocked here. Move to a regular text field and check again."
        case .unverified(let reason):
            reason.guidance
        }
    }

    var copyNotice: String {
        switch copyState {
        case .ready: "Copy Report replaces this Mac’s clipboard."
        case .copied: "Report copied to this Mac’s clipboard."
        case .failed: "Couldn’t copy the report. Try again."
        }
    }

    var announcement: String {
        if expanded { return report + "\n" + copyNotice }
        return "\(title). \(guidance) Choose Review Report in the waveform menu for details."
    }
}

enum EditorReport {
    static func text(
        for diagnostic: EditorDiagnostic,
        version: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
        build: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> String {
        let title = header(version: version, build: build, system: system)
        return ([title] + facts(for: diagnostic)).joined(separator: "\n")
    }

    static func header(
        version: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
        build: String? = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String,
        system: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion
    ) -> String {
        let app = release(version, build: build)
        let platform = "\(system.majorVersion).\(system.minorVersion).\(system.patchVersion)"
        return "Talk Dirty to Me \(app) · macOS \(platform)"
    }

    private static func release(_ version: String?, build: String?) -> String {
        let parts = version?.split(separator: ".", omittingEmptySubsequences: false) ?? []
        guard let version, let build, version != "0.0.0", parts.count == 3,
            parts.allSatisfy({ $0.wholeMatch(of: /0|[1-9][0-9]{0,3}/) != nil }),
            build.wholeMatch(of: /[1-9][0-9]{0,8}/) != nil
        else { return "(development)" }
        return "\(version) (\(build))"
    }

    private static func facts(for diagnostic: EditorDiagnostic) -> [String] {
        switch diagnostic {
        case .ready(let field, let method, let rangeOmitted, let secureInput):
            var facts = [
                "Planned delivery · \(method.label)", "Editor · \(field.label)",
                "Selection · \(rangeOmitted ? "Range omitted" : "Single range")",
                "Secure Input · \(secureInput ? "On" : "Off")"
            ]
            if method == .copy { facts.append("Reason · Temporary paste is off") }
            return facts
        case .unavailable(let issue):
            return ["Delivery · Copy only", "Reason · \(issue.reason)"]
        case .protectedField:
            return ["Delivery · Recording blocked", "Reason · Protected field"]
        case .unverified(let restriction):
            let signal = restriction == .signalChanged ? "Changed during check" : "On"
            return ["Delivery · Recording blocked", "Secure Input · \(signal)", "Reason · \(restriction.reason)"]
        }
    }
}

extension EditorDiagnostic.Field {
    var label: String {
        switch self {
        case .terminal: "Terminal pane"
        case .web: "Web editor"
        case .search: "Search field"
        case .textField: "Text field"
        case .textArea: "Text area"
        case .comboBox: "Combo box"
        case .custom: "Custom editor"
        }
    }
}

extension EditorDiagnostic.Method {
    fileprivate var label: String {
        switch self {
        case .insert: "Direct insertion"
        case .paste: "Temporary paste"
        case .copy: "Copy only"
        }
    }
}

extension EditorIssue {
    var reason: String {
        switch self {
        case .accessibility: "Typing access needed"
        case .focus: "Couldn’t identify the editor"
        case .browser: "No focused control in this window"
        case .changed: "Focus changed"
        case .readOnly: "Read-only field"
        case .selection: "No single cursor or selection"
        case .inaccessible: "Editor details unavailable"
        }
    }

    fileprivate var guidance: String {
        switch self {
        case .accessibility: "Open Privacy and allow this copy of Talk Dirty to Me to type in other apps."
        case .focus: "If the cursor is visible, choose Check Again. Otherwise, click in the text box first."
        case .browser: "Wait for the page to load, click the text box and choose Check Again before dictating."
        case .changed: "Keep the same field focused and check again."
        case .readOnly: "Choose a field that allows editing."
        case .selection: "Click once to place a single cursor and check again."
        case .inaccessible: "The editor shared too little information. Refocus the field and check again."
        }
    }
}

extension EditorDiagnostic.Restriction {
    fileprivate var reason: String {
        switch self {
        case .window: "No verified window"
        case .nonstandard: "Nonstandard control"
        case .signalChanged: "Secure Input changed"
        case .unavailable(let issue): issue.reason
        }
    }

    fileprivate var guidance: String {
        switch self {
        case .window: "The window couldn’t be verified. Click in an editor window and check again."
        case .nonstandard: "This control couldn’t be verified. Try a standard text field."
        case .signalChanged: "Secure Input changed during the check. Finish password entry and check again."
        case .unavailable(let issue): "\(issue.reason). \(issue.guidance)"
        }
    }
}
