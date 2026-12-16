import CryptoKit
import Foundation
import Security

public protocol HistoryKeys: Sendable {
    func key(create: Bool) throws(HistoryFailure) -> SymmetricKey
    func remove() throws(HistoryFailure)
}

public struct HistoryKeychain: HistoryKeys {
    typealias Attributes = [CFString: Any]

    var read: @Sendable (Attributes) -> (OSStatus, Data?) = { query in
        var value: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &value)
        return (status, value as? Data)
    }
    var insert: @Sendable (Attributes) -> OSStatus = { SecItemAdd($0 as CFDictionary, nil) }
    var delete: @Sendable (Attributes) -> OSStatus = { SecItemDelete($0 as CFDictionary) }

    public init() {}

    private var item: Attributes {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "com.gamov.TalkDirtyToMe.history",
            kSecAttrAccount: "local-v1",
            kSecAttrSynchronizable: false
        ]
    }

    public func key(create: Bool) throws(HistoryFailure) -> SymmetricKey {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        let (status, bytes) = read(query)
        if status == errSecSuccess {
            guard let bytes, bytes.count == 32 else { throw .key }
            return SymmetricKey(data: bytes)
        }
        guard status == errSecItemNotFound, create else { throw .key }
        let key = SymmetricKey(size: .bits256)
        var attributes = item
        attributes[kSecAttrLabel] = "Talk Dirty to Me — Local History"
        attributes[kSecValueData] = key.withUnsafeBytes { Data($0) }
        guard insert(attributes) == errSecSuccess else { throw .key }
        return key
    }

    public func remove() throws(HistoryFailure) {
        let result = delete(item)
        guard result == errSecSuccess || result == errSecItemNotFound else { throw .key }
    }
}
