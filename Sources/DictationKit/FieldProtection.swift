import ApplicationServices
import Foundation

struct ControlSnapshot<Element> {
    let role: String
    let subrole: String?
    let protected: Bool
    let parent: Element?

    var secure: Bool { protected || subrole == kAXSecureTextFieldSubrole }
}

enum FieldProtection: Equatable {
    case clear, secure, unknown

    static func assess<Element>(
        _ first: ControlSnapshot<Element>,
        read: (Element) -> ControlSnapshot<Element>?
    ) -> FieldProtection {
        var current = first
        // Web accessibility trees can be deep or cyclic. Stop at the containing window.
        for _ in 0..<16 {
            if current.secure { return .secure }
            if current.role == kAXWindowRole || current.role == kAXApplicationRole { return .clear }
            guard let parent = current.parent else { return .clear }
            guard let next = read(parent) else { return .unknown }
            current = next
        }
        return .unknown
    }
}

extension ControlSnapshot where Element == AXUIElement {
    private static var names: CFArray {
        [kAXRoleAttribute, kAXSubroleAttribute, "AXProtectedContent", kAXParentAttribute] as CFArray
    }

    static func read(_ element: AXUIElement) -> Self? {
        guard AXUIElementSetMessagingTimeout(element, 0.1) == .success else { return nil }
        var raw: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, names, [], &raw) == .success,
            let values = raw as? [AnyObject]
        else { return nil }
        return decode(values)
    }

    static func decode(_ values: [AnyObject]) -> Self? {
        guard values.count == 4, let role = values[0] as? String else { return nil }
        let subrole = values[1] as? String
        let protected = (values[2] as? Bool) == true
        if protected || subrole == kAXSecureTextFieldSubrole {
            return Self(role: role, subrole: subrole, protected: protected, parent: nil)
        }
        guard subrole != nil || absent(values[1]), values[2] is Bool || absent(values[2]) else { return nil }
        let parent: AXUIElement?
        if CFGetTypeID(values[3]) == AXUIElementGetTypeID() {
            parent = unsafeDowncast(values[3], to: AXUIElement.self)
        } else {
            guard absent(values[3]) else { return nil }
            parent = nil
        }
        return Self(role: role, subrole: subrole, protected: protected, parent: parent)
    }

    private static func absent(_ value: AnyObject) -> Bool {
        if value is NSNull { return true }
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return false }
        let boxed = unsafeDowncast(value, to: AXValue.self)
        var code = AXError.failure
        guard AXValueGetType(boxed) == .axError, AXValueGetValue(boxed, .axError, &code) else { return false }
        return code == .attributeUnsupported || code == .noValue
    }
}
