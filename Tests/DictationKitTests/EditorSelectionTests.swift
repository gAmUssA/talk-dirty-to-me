import AppKit
import ApplicationServices
import Testing

@testable import DictationKit

private func boxedRange(_ location: Int, _ length: Int = 0) throws -> AXValue {
    var range = CFRange(location: location, length: length)
    return try #require(AXValueCreate(.cfRange, &range))
}

@Test func exactlyOneUnambiguousCaretCanUseEitherRangeAttribute() throws {
    let absent = NSNull()
    let selection = try boxedRange(4, 6)
    let multiple = [selection] as NSArray
    let different = try boxedRange(5, 6)
    let longer = try boxedRange(4, 7)
    for (single, ranges) in [
        (selection as AnyObject, absent as AnyObject), (absent, multiple), (selection, multiple)
    ] {
        let range = try #require(EditorSelection.decode(single, ranges))
        #expect(range.location == 4)
        #expect(range.length == 6)
    }
    var failed = AXError.cannotComplete
    let unavailable = try #require(AXValueCreate(.axError, &failed))
    for invalid in [
        different, longer, try boxedRange(-1), try boxedRange(NSNotFound), try boxedRange(5, -3),
        try boxedRange(Int.max - 2, 2), unavailable
    ] {
        #expect(EditorSelection.decode(invalid, multiple) == nil)
        #expect(EditorSelection.decode(selection, [invalid] as NSArray) == nil)
    }
    for invalid in [unavailable as AnyObject, "range" as NSString, [] as NSArray, [selection, longer] as NSArray] {
        #expect(EditorSelection.decode(selection, invalid) == nil)
    }
    #expect(EditorSelection.decode(absent, absent) == nil)
    #expect(EditorSelection.decode(try boxedRange(0), [] as NSArray)?.location == 0)
    #expect(EditorSelection.decode(absent, [] as NSArray) == nil)
    #expect(EditorSelection.decode(absent, [try boxedRange(0)] as NSArray)?.location == 0)
}

@Test func missingSelectionsAreDistinctFromFailedAndAmbiguousReads() throws {
    let absent = NSNull()
    let unspecified = try boxedRange(NSNotFound)
    let caret = try boxedRange(0)
    var failed = AXError.cannotComplete
    let timeout = try #require(AXValueCreate(.axError, &failed))
    #expect(EditorSelection.omitsRange(absent, absent))
    #expect(EditorSelection.omitsRange(absent, [] as NSArray))
    #expect(EditorSelection.omitsRange(unspecified, absent))
    #expect(EditorSelection.omitsRange(unspecified, [unspecified] as NSArray))
    for invalid in [timeout, try boxedRange(-1), try boxedRange(NSNotFound, 1), caret] {
        #expect(!EditorSelection.omitsRange(invalid, absent))
        #expect(!EditorSelection.omitsRange(unspecified, [invalid] as NSArray))
    }
    #expect(!EditorSelection.omitsRange(absent, timeout))
    #expect(!EditorSelection.omitsRange(absent, [absent] as NSArray))
    #expect(!EditorSelection.omitsRange(absent, [unspecified, unspecified] as NSArray))
    #expect(!EditorSelection.omitsRange(caret, [caret, caret] as NSArray))
}

@Test func manualAttributeReadsKeepUnsupportedAndFailedResultsSeparate() throws {
    let names = [kAXRoleAttribute, kAXSubroleAttribute, "AXProtectedContent", kAXParentAttribute]
    let values = AXMetadata.individually(names) { name, value in
        switch name {
        case kAXRoleAttribute:
            value = kAXTextFieldRole as NSString
            return .success
        case kAXSubroleAttribute: return .noValue
        default: return .attributeUnsupported
        }
    }
    let decoded = try #require(values)
    let snapshot = try #require(ControlSnapshot<AXUIElement>.decode(decoded))
    #expect(snapshot.role == kAXTextFieldRole)
    #expect(!snapshot.secure)
    for error in [AXError.cannotComplete, .invalidUIElement, .failure, .success] {
        #expect(AXMetadata.individually(names) { _, _ in error } == nil)
    }
}

@Test func textSettersOrExplicitEditabilityAreRequiredForAutomaticDelivery() {
    func supports(_ selection: Bool?, _ value: Bool?, editable: Bool? = nil, enabled: Bool? = nil) -> Bool {
        EditorSelection(
            range: CFRange(), enabled: enabled, editable: editable,
            writesSelection: selection, writesValue: value
        ).supportsEditing
    }
    #expect(supports(true, nil))
    #expect(supports(false, true))
    #expect(supports(nil, nil, editable: true))
    #expect(!supports(false, false))
    #expect(!supports(nil, nil))
    #expect(!supports(true, true, editable: false))
    #expect(!supports(true, true, enabled: false))
}

@Test func protectionWalkHandlesDeepPagesAndStopsAtFirstCycle() {
    let first = ControlSnapshot(role: kAXStaticTextRole, subrole: nil, protected: false, parent: 1)
    func chain(_ boundary: Int, protected: Bool) -> FieldProtection {
        FieldProtection.assess(first) { index in
            ControlSnapshot(
                role: index == boundary ? kAXWindowRole : kAXGroupRole, subrole: nil,
                protected: protected && index == boundary, parent: index + 1)
        }
    }
    #expect(chain(24, protected: false) == .clear)
    #expect(chain(24, protected: true) == .secure)
    #expect(chain(32, protected: false) == .clear)
    #expect(chain(32, protected: true) == .secure)
    #expect(chain(33, protected: false) == .unknown)
    #expect(chain(40, protected: false) == .unknown)
    var reads = 0
    let result = FieldProtection.assess(first) { _ in
        reads += 1
        return first
    }
    #expect(result == .unknown)
    #expect(reads == 1)
}

@Test func knownSecureFlagsWinEvenIfTheRoleIsMissing() {
    typealias Control = ControlSnapshot<AXUIElement>
    let absent = NSNull()
    let secure = kAXSecureTextFieldSubrole as NSString
    #expect(Control.decode([absent, absent, true as NSNumber, absent])?.secure == true)
    #expect(Control.decode([absent, secure, absent, absent])?.secure == true)
    #expect(Control.decode([secure, absent, absent, absent])?.secure == true)
    #expect(Control.decode([absent, absent, absent, absent]) == nil)
}
