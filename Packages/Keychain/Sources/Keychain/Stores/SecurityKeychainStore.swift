import Foundation
import Security

/// One place items are kept, so the Mac can move them between two keychains.
protocol KeychainStore: Sendable {
    func save(key: String, data: Data) throws
    func add(key: String, data: Data) throws -> Bool
    func load(key: String) throws -> Data?
    func delete(key: String) throws
    /// Every key held in this store's service and access group.
    func allKeys() throws -> [String]
}

extension KeychainStore {
    func allKeys() throws -> [String] {
        []
    }
}

/// Thin wrapper over `Security`'s generic password item calls. Not a singleton: callers
/// construct one with an explicit `KeychainConfiguration` and hand it to `KeychainClient`.
struct SecurityKeychainStore: KeychainStore {
    let configuration: KeychainConfiguration
    /// macOS only: the data protection keychain (the iOS style one, device bound, no access
    /// prompts) instead of the legacy file keychain. iOS only has the former.
    var shouldUseDataProtectionKeychain = false

    func save(key: String, data: Data) throws {
        guard try !add(key: key, data: data) else { return }
        let attributesToUpdate: [CFString: Any] = [kSecValueData: data]
        let status = SecItemUpdate(baseQuery(for: key) as CFDictionary, attributesToUpdate as CFDictionary)
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func add(key: String, data: Data) throws -> Bool {
        var query = baseQuery(for: key)
        query[kSecValueData] = data
        query[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        switch SecItemAdd(query as CFDictionary, nil) {
        case errSecSuccess: return true
        case errSecDuplicateItem: return false
        case let status: throw KeychainError.unexpectedStatus(status)
        }
    }

    func load(key: String) throws -> Data? {
        var query = baseQuery(for: key)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
        guard let data = result as? Data else {
            throw KeychainError.unexpectedItemFormat
        }
        return data
    }

    func delete(key: String) throws {
        let query = baseQuery(for: key)
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func allKeys() throws -> [String] {
        var query = baseQuery(for: nil)
        query[kSecReturnAttributes] = true
        query[kSecMatchLimit] = kSecMatchLimitAll

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return []
        }
        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }
        guard let items = result as? [[CFString: Any]] else {
            throw KeychainError.unexpectedItemFormat
        }
        return items.compactMap { $0[kSecAttrAccount] as? String }
    }

    private func baseQuery(for key: String?) -> [CFString: Any] {
        var query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: configuration.service,
        ]
        if let key {
            query[kSecAttrAccount] = key
        }
        if let accessGroup = configuration.accessGroup {
            query[kSecAttrAccessGroup] = accessGroup
        }
        #if os(macOS)
            // Always explicit on the Mac: with keychain access groups in the entitlements, a query
            // that leaves this out goes to the data protection keychain too, so clearing the legacy
            // copy after a save deleted the item that had just been saved there.
            query[kSecUseDataProtectionKeychain] = shouldUseDataProtectionKeychain
        #else
            if shouldUseDataProtectionKeychain {
                query[kSecUseDataProtectionKeychain] = true
            }
        #endif
        return query
    }
}
