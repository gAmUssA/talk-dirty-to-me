import CryptoKit
import Foundation
import Security
import Synchronization
import Testing

@testable import DictationKit

private func checkHistoryItem(_ attributes: HistoryKeychain.Attributes) {
    #expect(attributes[kSecClass] as? String == kSecClassGenericPassword as String)
    #expect(attributes[kSecAttrService] as? String == "com.gamov.TalkDirtyToMe.history")
    #expect(attributes[kSecAttrAccount] as? String == "local-v1")
    #expect(attributes[kSecAttrSynchronizable] as? Bool == false)
}

@Test func historyKeyIsLocalAndOnlyCreatedOnOptIn() throws {
    let bytes = Mutex<Data?>(nil)
    var keys = HistoryKeychain()
    keys.read = { query in
        checkHistoryItem(query)
        #expect(query[kSecReturnData] as? Bool == true)
        #expect(query[kSecMatchLimit] as? String == kSecMatchLimitOne as String)
        return bytes.withLock { $0 == nil ? (errSecItemNotFound, nil) : (errSecSuccess, $0) }
    }
    keys.insert = { attributes in
        checkHistoryItem(attributes)
        bytes.withLock { $0 = attributes[kSecValueData] as? Data }
        return errSecSuccess
    }
    keys.delete = { attributes in
        checkHistoryItem(attributes)
        return bytes.withLock { data in
            defer { data = nil }
            return data == nil ? errSecItemNotFound : errSecSuccess
        }
    }
    #expect(throws: HistoryFailure.key) { try keys.key(create: false) }
    #expect(bytes.withLock { $0 == nil })
    let created = try keys.key(create: true)
    #expect(created.bitCount == 256)
    let reread = try keys.key(create: false)
    #expect(created == reread)
    try keys.remove()
    try keys.remove()
    #expect(throws: HistoryFailure.key) { try keys.key(create: false) }
}

@Test func failedKeychainOperationsNeverFallBackToUnencryptedStorage() {
    var keys = HistoryKeychain()
    keys.insert = { _ in errSecAuthFailed }
    keys.delete = { _ in errSecAuthFailed }
    keys.read = { _ in (errSecItemNotFound, nil) }
    #expect(throws: HistoryFailure.key) { try keys.key(create: true) }
    keys.insert = { _ in
        Issue.record("Do not replace an existing key")
        return errSecAuthFailed
    }
    keys.read = { _ in (errSecInteractionNotAllowed, nil) }
    #expect(throws: HistoryFailure.key) { try keys.key(create: true) }
    keys.read = { _ in (errSecSuccess, Data(repeating: 8, count: 31)) }
    #expect(throws: HistoryFailure.key) { try keys.key(create: true) }
    #expect(throws: HistoryFailure.key) { try keys.remove() }
}
