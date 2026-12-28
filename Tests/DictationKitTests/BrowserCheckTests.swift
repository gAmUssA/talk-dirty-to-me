import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

@Test @MainActor func browserIdentityRequiresTheOriginalAppEvenWithoutALaunchDate() throws {
    let original = LocalEditor.owner
    let pid = original.processIdentifier
    let same = try #require(NSRunningApplication(processIdentifier: pid))
    let date = original.launchDate
    #expect(BrowserCheck.sameLaunch(original, pid: pid, date: date, front: same))
    #expect(!BrowserCheck.sameLaunch(original, pid: -1, date: date, front: same))
    #expect(!BrowserCheck.sameLaunch(original, pid: pid + 1, date: date, front: same))
    #expect(!BrowserCheck.sameLaunch(original, pid: pid, date: date, front: nil))
    let changed = date?.addingTimeInterval(1) ?? Date(timeIntervalSince1970: 1)
    #expect(!BrowserCheck.sameLaunch(original, pid: pid, date: changed, front: same))
}

@Test @MainActor func browserReadinessHostsDoNotExpandPasteAuthority() {
    for id in ["com.google.Chrome", "com.brave.Browser"] {
        #expect(BrowserCheck.supports(id))
        #expect(EditorProcess(pid: 8, bundleID: id).host == .webPaste(.page))
    }
    for id in [
        "com.microsoft.edgemac", "company.thebrowser.Browser", "com.vivaldi.Vivaldi",
        "org.chromium.Chromium", "com.google.Chrome.beta"
    ] {
        #expect(BrowserCheck.supports(id))
        #expect(EditorProcess(pid: 8, bundleID: id).host == .editor)
    }
    for id in [nil, "com.google.Chrome.helper", "com.brave.Browser2", "com.apple.Terminal", "com.apple.Safari"] {
        #expect(!BrowserCheck.supports(id))
    }
}

@Test func browserRequiresAnEmptyVerifiedWindowAcrossAllFocusLinks() {
    var active: FocusLink<Int> = .reported(2)
    var app: FocusLink<Int> = .reported(nil)
    var container: FocusLink<Int> = .reported(nil)
    let reader = EditorFocus<Int>(
        belongsToApp: { $0 < 10 },
        link: { id, key in
            if key == kAXFocusedWindowAttribute { return active }
            return id == 1 ? app : container
        },
        read: { id in
            if id == 5 { return nil }
            return ControlSnapshot(
                role: id == 3 ? kAXApplicationRole : kAXWindowRole, subrole: nil, protected: id == 4, parent: nil)
        },
        selection: { _, _ in
            Issue.record("Unexpected range read")
            return nil
        })
    func check(_ system: Int? = nil) -> Int? { reader.emptyWindow(application: 1, systemFocus: system) }
    #expect(check() == 2)
    app = .reported(1)
    container = .reported(2)
    #expect(check(2) == 2)
    #expect(check(3) == nil)
    for invalid in [FocusLink<Int>.failed, .reported(3)] {
        app = invalid
        #expect(check() == nil)
        app = .reported(nil)
        container = invalid
        #expect(check() == nil)
        container = .reported(nil)
    }
    for invalid in [
        FocusLink<Int>.failed, .reported(nil), .reported(1), .reported(3), .reported(4), .reported(5), .reported(10)
    ] {
        active = invalid
        #expect(check() == nil)
    }
}

@MainActor
final class BrowserSamples {
    let samples = FocusSamples()
    var sameWindow = true
    var cause: EditorIssue?
    var inputCount: UInt32 = 0
    var secureInput = false
    var signal: ((BrowserNotifications) -> Void)?
    weak var observer: BrowserNotifications?
    var posted: [CGEventType] = []
    var waits = 0
    var afterWait: (() -> Void)?
    var afterCaret: (() -> Void)?
    var reads = 0
    var browser: BrowserCheck {
        BrowserCheck(
            pid: getpid(), window: samples.window, isCurrent: { [unowned self] in sameWindow },
            secureInput: { [unowned self] in secureInput },
            wait: { [unowned self] notifications in
                waits += 1
                observer = notifications
                signal?(notifications)
                afterWait?()
                return cause
            })
    }
    lazy var service = TextInsertionService(
        board: samples.board,
        post: { [unowned self] event, pid in
            #expect(pid == getpid())
            posted.append(event.type)
        },
        waitForCaret: { [unowned self] in
            samples.waits += 1
            afterCaret?()
        },
        inputCounts: { [unowned self] in [inputCount] },
        checkForeground: { [unowned self] in
            reads += 1
            return (samples.service.foreground(), browser)
        }, foreground: { [unowned self] in samples.service.foreground() })

    func diagnose(_ sequence: [FocusSamples.Reading], paste: Bool = true) async throws -> EditorDiagnostic {
        samples.readings = sequence
        var result: EditorDiagnostic?
        let task = service.diagnoseWhenReady(allowPaste: paste) { diagnostic, _ in
            #expect(result == nil)
            result = diagnostic
        }
        await task?.value
        #expect(samples.readings.isEmpty)
        #expect(posted.isEmpty)
        return try #require(result)
    }
}

@Test @MainActor func browserTimeoutIsDiagnosticOnlyAndWaitsAtMostOnce() async throws {
    let session = BrowserSamples()
    let samples = session.samples
    defer { samples.board.releaseGlobally() }
    let initial = samples.board.changeCount
    let missing = FocusSamples.Reading.unavailable(.focus)
    let ready = samples.reading(range: CFRange(), web: true)
    let outcomes: [(FocusSamples.Reading, EditorDiagnostic)] = [
        (missing, .unavailable(.browser)), (.secure, .protectedField),
        (.unavailable(.readOnly), .unavailable(.readOnly)),
        (.unverifiedSecureInput(.window), .unverified(.window)),
        (samples.reading(range: CFRange(), pid: 9), .unavailable(.changed)),
        (samples.reading(range: CFRange(), container: samples.field), .unavailable(.changed)),
        (samples.reading(range: CFRange(), secureInput: true), .unverified(.signalChanged)),
        (ready, .ready(.web, .paste, rangeOmitted: false, secureInput: false))
    ]
    for (next, expected) in outcomes {
        #expect(try await session.diagnose([missing, next]) == expected)
    }
    let late = try await session.diagnose([missing, samples.reading(web: true), ready], paste: false)
    #expect(late == .ready(.web, .copy, rangeOmitted: false, secureInput: false))
    #expect(samples.waits == 1)
    #expect(session.waits == outcomes.count + 1)
    samples.readings = [missing, ready, missing]
    let task = session.service.inspectWhenReady(allowPaste: true) { check in
        #expect(check.diagnostic == .unavailable(.focus))
    }
    await task?.value
    #expect(session.waits == outcomes.count + 2)
    #expect(session.service.capture().plan(allowPaste: true) == .copyOnly)
    #expect(session.reads == 2 * (outcomes.count + 2))
    #expect(session.posted.isEmpty)
    #expect(samples.board.changeCount == initial)
}

@Test @MainActor func browserChecksRevalidateTheOriginalProcessAfterALateCaret() async throws {
    let session = BrowserSamples()
    defer { session.samples.board.releaseGlobally() }
    session.afterCaret = { [unowned session] in session.sameWindow = false }
    let outcome = try await session.diagnose([
        .unavailable(.focus), session.samples.reading(web: true),
        session.samples.reading(range: CFRange(), web: true)
    ])
    #expect(outcome == .unavailable(.changed))
    #expect(session.samples.waits == 1 && session.waits == 1)
}

@Test @MainActor func browserReadinessStopsOnChangedWindowsProtectionAndCancellation() async throws {
    let session = BrowserSamples()
    defer { session.samples.board.releaseGlobally() }
    let missing = FocusSamples.Reading.unavailable(.focus)
    #expect(try await session.diagnose([.secure]) == .protectedField)
    #expect(try await session.diagnose([.unavailable(.selection)]) == .unavailable(.selection))
    session.sameWindow = false
    #expect(try await session.diagnose([missing]) == .unavailable(.changed))
    #expect(session.waits == 0)
    session.sameWindow = true
    session.cause = .inaccessible
    #expect(try await session.diagnose([missing]) == .unavailable(.inaccessible))
    session.cause = nil
    session.afterWait = { [unowned session] in session.sameWindow = false }
    #expect(try await session.diagnose([missing]) == .unavailable(.changed))
    session.sameWindow = true
    session.samples.readings = [missing]
    let task = try #require(
        session.service.diagnoseWhenReady(allowPaste: true) { _, _ in Issue.record("Cancelled check reported") })
    task.cancel()
    await task.value
    #expect(session.waits == 2)
    #expect(session.reads == 6)
}
