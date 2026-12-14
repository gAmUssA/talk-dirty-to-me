import Carbon.HIToolbox
import Foundation

public enum KeyAction: Equatable, Sendable {
    case toggle, begin, finish, cancel
}

struct PressState {
    private var held = false
    private var requiresRelease = false

    func escapeModifiers(for shortcut: Shortcut?) -> [Int] {
        guard held, requiresRelease, let shortcut else { return [0] }
        return [0, shortcut.binding.modifiers]
    }

    mutating func endSession() {
        requiresRelease = false
    }

    mutating func action(press: Bool, holdToTalk: Bool) -> KeyAction? {
        if press {
            guard !held else { return nil }
            held = true
            requiresRelease = holdToTalk
            return holdToTalk ? .begin : .toggle
        }
        guard held else { return nil }
        held = false
        return requiresRelease ? .finish : nil
    }
}

extension Shortcut {
    var binding: (key: Int, modifiers: Int) {
        switch self {
        case .optionSpace: (kVK_Space, optionKey)
        case .controlSpace: (kVK_Space, controlKey)
        case .controlOptionSpace: (kVK_Space, controlKey | optionKey)
        case .commandShiftD: (kVK_ANSI_D, cmdKey | shiftKey)
        case .optionShiftD: (kVK_ANSI_D, optionKey | shiftKey)
        }
    }
}

@MainActor
public final class GlobalShortcut {
    enum Failure: LocalizedError {
        case install(OSStatus)
        case conflict(String, OSStatus)
        case release(OSStatus)
        var errorDescription: String? {
            switch self {
            case .install(let code): "Could not install the keyboard handler (\(code)). Use the menu bar."
            case .conflict(let label, let code): "\(label) is unavailable (\(code)). Choose another shortcut."
            case .release(let code): "Could not release a shortcut (\(code)). Restart the application."
            }
        }
    }

    private static weak var owner: GlobalShortcut?
    private static let signature: OSType = 0x5444_544D
    private var handler: EventHandlerRef?
    private var dictation: EventHotKeyRef?
    private var escapes: [UInt32: EventHotKeyRef] = [:]
    private var bound: Shortcut?
    private var keys = PressState()
    public var holdToTalk = false
    public var onAction: ((KeyAction) -> Void)?

    public init() {}

    private func install() throws {
        guard handler == nil else { return }
        guard Self.owner == nil else { throw DictationError.busy }
        var events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let result = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, _ in
                guard let event, Thread.isMainThread else { return OSStatus(eventNotHandledErr) }
                var identifier = EventHotKeyID()
                let status = GetEventParameter(
                    event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                    nil, MemoryLayout<EventHotKeyID>.size, nil, &identifier
                )
                guard status == noErr else { return status }
                let press = GetEventKind(event) == UInt32(kEventHotKeyPressed)
                let signature = identifier.signature
                let key = identifier.id
                return MainActor.assumeIsolated {
                    guard signature == GlobalShortcut.signature, let owner = GlobalShortcut.owner else {
                        return OSStatus(eventNotHandledErr)
                    }
                    owner.handle(key: key, press: press)
                    return noErr
                }
            }, events.count, &events, nil, &handler)
        guard result == noErr else { throw Failure.install(result) }
        Self.owner = self
    }

    private func handle(key: UInt32, press: Bool) {
        if press, escapes[key] != nil {
            onAction?(.cancel)
        } else if key == 1, let action = keys.action(press: press, holdToTalk: holdToTalk) {
            onAction?(action)
        }
    }

    private func register(
        _ key: Int, modifiers: Int, identifier: UInt32, title: String
    ) throws -> EventHotKeyRef {
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(key), UInt32(modifiers), EventHotKeyID(signature: Self.signature, id: identifier),
            GetApplicationEventTarget(), 0, &reference
        )
        guard status == noErr, let reference else { throw Failure.conflict(title, status) }
        return reference
    }

    public func bind(_ shortcut: Shortcut) throws {
        try install()
        guard shortcut != bound else { return }
        let binding = shortcut.binding
        let next = try register(binding.key, modifiers: binding.modifiers, identifier: 1, title: shortcut.title)
        if let dictation {
            let status = UnregisterEventHotKey(dictation)
            if status != noErr {
                let cleanup = UnregisterEventHotKey(next)
                throw Failure.release(cleanup == noErr ? status : cleanup)
            }
        }
        keys = PressState()
        dictation = next
        bound = shortcut
    }

    public func listenForEscape(_ active: Bool) throws {
        if active {
            try install()
            for (offset, modifiers) in keys.escapeModifiers(for: bound).enumerated() {
                let identifier = UInt32(2 + offset)
                guard escapes[identifier] == nil else { continue }
                escapes[identifier] = try register(
                    kVK_Escape, modifiers: modifiers, identifier: identifier,
                    title: offset == 0 ? "Escape" : "Escape with the shortcut modifiers")
            }
            return
        }
        keys.endSession()
        var failure: OSStatus?
        for (identifier, ref) in escapes {
            let result = UnregisterEventHotKey(ref)
            if result == noErr {
                escapes[identifier] = nil
            } else {
                failure = result
            }
        }
        if let failure { throw Failure.release(failure) }
    }

    public func close() throws {
        try listenForEscape(false)
        if let dictation {
            let result = UnregisterEventHotKey(dictation)
            guard result == noErr else { throw Failure.release(result) }
            self.dictation = nil
            bound = nil
        }
        if let handler {
            let result = RemoveEventHandler(handler)
            guard result == noErr else { throw Failure.release(result) }
            self.handler = nil
            Self.owner = nil
        }
    }
}
