import Carbon.HIToolbox
import Testing

@testable import DictationKit

@Test func handlesOneActionPerPhysicalPress() {
    var key = PressState()
    let sequence = [false, true, true, false, true, false].map { key.action(press: $0, holdToTalk: false) }
    #expect(sequence == [nil, .toggle, nil, nil, .toggle, nil])
}

@Test func releaseUsesModeAtKeyDown() {
    var key = PressState()
    let first = key.action(press: true, holdToTalk: true)
    let duplicate = key.action(press: true, holdToTalk: true)
    let release = key.action(press: false, holdToTalk: false)
    let late = key.action(press: false, holdToTalk: true)
    #expect(first == .begin)
    #expect(duplicate == nil)
    #expect(release == .finish)
    #expect(late == nil)
    let bindings = Shortcut.allCases.map { "\($0.binding.key)-\($0.binding.modifiers)" }
    #expect(Set(bindings).count == bindings.count)
}

@Test func cancellationIncludesHeldModifiersOnlyForPushToTalk() {
    var key = PressState()
    #expect(key.escapeModifiers(for: .optionSpace) == [0])
    #expect(key.action(press: true, holdToTalk: false) == .toggle)
    #expect(key.escapeModifiers(for: .optionSpace) == [0])
    #expect(key.action(press: false, holdToTalk: false) == nil)
    #expect(key.action(press: true, holdToTalk: true) == .begin)
    #expect(key.escapeModifiers(for: nil) == [0])
    #expect(key.escapeModifiers(for: .optionSpace) == [0, optionKey])
    #expect(key.escapeModifiers(for: .controlOptionSpace) == [0, controlKey | optionKey])
    #expect(key.escapeModifiers(for: .commandShiftD) == [0, cmdKey | shiftKey])
    key.endSession()
    #expect(key.escapeModifiers(for: .optionSpace) == [0])
    #expect(key.action(press: true, holdToTalk: true) == nil)
    #expect(key.action(press: false, holdToTalk: true) == nil)
    #expect(key.action(press: true, holdToTalk: true) == .begin)
    #expect(key.action(press: false, holdToTalk: true) == .finish)
    #expect(key.escapeModifiers(for: .optionSpace) == [0])
}
