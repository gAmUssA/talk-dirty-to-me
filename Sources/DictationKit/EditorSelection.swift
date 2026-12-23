import ApplicationServices
import Foundation

struct EditorSelection {
    let range: CFRange?
    let enabled: Bool?
    let editable: Bool?
    let writesSelection: Bool?
    let writesValue: Bool?
    var rangeOmitted = false

    var supportsEditing: Bool {
        enabled != false && editable != false
            && (writesSelection == true || writesValue == true || editable == true)
    }

    private static func rawRange(_ raw: AnyObject) -> CFRange? {
        guard CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let boxed = unsafeDowncast(raw, to: AXValue.self)
        var range = CFRange()
        guard AXValueGetType(boxed) == .cfRange, AXValueGetValue(boxed, .cfRange, &range) else { return nil }
        return range
    }

    private static func unpack(_ raw: AnyObject) -> CFRange? {
        guard let range = rawRange(raw),
            range.location >= 0, range.length >= 0, range.length < NSNotFound - range.location
        else { return nil }
        return range
    }

    // A host can explicitly omit its range. Never treat failed reads or conflicting ranges as an omission.
    static func omitsRange(_ single: AnyObject, _ multiple: AnyObject) -> Bool {
        func missing(_ value: AnyObject) -> Bool {
            if AXMetadata.absent(value) { return true }
            guard let range = rawRange(value) else { return false }
            return range.location == NSNotFound && range.length == 0
        }
        guard missing(single) else { return false }
        if AXMetadata.absent(multiple) { return true }
        guard let items = multiple as? [AnyObject] else { return false }
        return items.isEmpty || (items.count == 1 && !AXMetadata.absent(items[0]) && missing(items[0]))
    }

    // Some editors expose only the plural attribute. A multi-cursor edit can touch unrelated text.
    static func decode(_ single: AnyObject, _ multiple: AnyObject) -> CFRange? {
        if AXMetadata.absent(multiple) { return unpack(single) }
        guard let items = multiple as? [AnyObject] else { return nil }
        if items.isEmpty, let caret = unpack(single), caret.length == 0 { return caret }
        guard items.count == 1, let only = unpack(items[0]) else { return nil }
        if AXMetadata.absent(single) { return only }
        guard let primary = unpack(single), primary.location == only.location, primary.length == only.length
        else { return nil }
        return primary
    }

    static func read(_ element: AXUIElement, webText: Bool) -> Self? {
        let names = [
            kAXEnabledAttribute, "AXEditable", kAXIsEditableAttribute, kAXSelectedTextRangeAttribute,
            kAXSelectedTextRangesAttribute
        ]
        guard let values = AXMetadata.read(names, from: element),
            values.prefix(3).allSatisfy({ $0 is Bool || AXMetadata.absent($0) })
        else { return nil }
        let flags = values[1...2].compactMap { $0 as? Bool }
        let editable = flags.contains(false) ? false : flags.first
        let range = decode(values[3], values[4])
        let omitted = range == nil && omitsRange(values[3], values[4])
        let selection = writable(element, kAXSelectedTextAttribute)
        let checkValue = selection != true || ((webText || omitted) && editable == nil)
        let value = checkValue ? writable(element, kAXValueAttribute) : nil
        return Self(
            range: range, enabled: values[0] as? Bool, editable: editable,
            writesSelection: selection, writesValue: value,
            rangeOmitted: omitted)
    }

    private static func writable(_ element: AXUIElement, _ attribute: String) -> Bool? {
        var writable = DarwinBoolean(false)
        guard AXUIElementIsAttributeSettable(element, attribute as CFString, &writable) == .success else {
            return nil
        }
        return writable.boolValue
    }
}
