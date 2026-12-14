import ApplicationServices
import Foundation

struct ControlSnapshot<Element> {
    let role: String
    let subrole: String?
    let protected: Bool
    let parent: Element?

    var secure: Bool { protected || role == kAXSecureTextFieldSubrole || subrole == kAXSecureTextFieldSubrole }
}

enum FieldProtection: Equatable {
    case clear, secure, unknown

    static func assess<Element: Equatable>(
        _ first: ControlSnapshot<Element>,
        visit: (Element, ControlSnapshot<Element>) -> Void = { _, _ in },
        read: (Element) -> ControlSnapshot<Element>?
    ) -> FieldProtection {
        var current = first
        var seen: [Element] = []
        // Web accessibility trees can be deep or cyclic. Stop at the containing window.
        while true {
            if current.secure { return .secure }
            if current.role == kAXWindowRole || current.role == kAXApplicationRole { return .clear }
            guard let parent = current.parent else { return .clear }
            guard seen.count < 32, !seen.contains(parent), let next = read(parent) else { return .unknown }
            seen.append(parent)
            visit(parent, next)
            current = next
        }
    }
}

extension ControlSnapshot where Element == AXUIElement {
    static func read(_ element: AXUIElement) -> Self? {
        let names = [kAXRoleAttribute, kAXSubroleAttribute, "AXProtectedContent", kAXParentAttribute]
        guard let values = AXMetadata.read(names, from: element) else { return nil }
        return decode(values)
    }

    static func decode(_ values: [AnyObject]) -> Self? {
        guard values.count == 4 else { return nil }
        let role = values[0] as? String
        let subrole = values[1] as? String
        let protected = (values[2] as? Bool) == true
        if protected || role == kAXSecureTextFieldSubrole || subrole == kAXSecureTextFieldSubrole {
            return Self(role: role ?? kAXUnknownRole, subrole: subrole, protected: protected, parent: nil)
        }
        guard let role, subrole != nil || AXMetadata.absent(values[1]),
            values[2] is Bool || AXMetadata.absent(values[2])
        else { return nil }
        let parent: AXUIElement?
        if CFGetTypeID(values[3]) == AXUIElementGetTypeID() {
            parent = unsafeDowncast(values[3], to: AXUIElement.self)
        } else {
            guard AXMetadata.absent(values[3]) else { return nil }
            parent = nil
        }
        return Self(role: role, subrole: subrole, protected: protected, parent: parent)
    }
}

enum AXMetadata {
    static func read(_ names: [String], from element: AXUIElement) -> [AnyObject]? {
        guard AXUIElementSetMessagingTimeout(element, 0.1) == .success else { return nil }
        var raw: CFArray?
        let result = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &raw)
        if result == .success, let values = raw as? [AnyObject], values.count == names.count {
            return values
        }
        guard result == .attributeUnsupported || result == .notImplemented || result == .failure else {
            return nil
        }
        return individually(names) { name, output in
            AXUIElementCopyAttributeValue(element, name as CFString, &output)
        }
    }

    static func individually(
        _ names: [String], read: (String, inout CFTypeRef?) -> AXError
    ) -> [AnyObject]? {
        var values: [AnyObject] = []
        for name in names {
            var raw: CFTypeRef?
            switch read(name, &raw) {
            case .success:
                guard let raw else { return nil }
                values.append(raw)
            case .attributeUnsupported, .noValue: values.append(NSNull())
            default: return nil
            }
        }
        return values
    }

    static func absent(_ value: AnyObject) -> Bool {
        if value is NSNull { return true }
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return false }
        let boxed = unsafeDowncast(value, to: AXValue.self)
        var code = AXError.failure
        guard AXValueGetType(boxed) == .axError, AXValueGetValue(boxed, .axError, &code) else { return false }
        return code == .attributeUnsupported || code == .noValue
    }
}
