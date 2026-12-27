import Foundation
import Security

struct MacKeychainStore: KeychainStore {
    let modern: any KeychainStore
    let legacy: any KeychainStore

    func save(key: String, data: Data) throws {
        do {
            try modern.save(key: key, data: data)
        } catch let error where Self.isMissingEntitlement(error) {
            try legacy.save(key: key, data: data)
            return
        }
        try? legacy.delete(key: key)
    }

    func add(key: String, data: Data) throws -> Bool {
        do {
            guard try modern.add(key: key, data: data) else { return false }
        } catch let error where Self.isMissingEntitlement(error) {
            return try legacy.add(key: key, data: data)
        }
        try? legacy.delete(key: key)
        return true
    }

    func load(key: String) throws -> Data? {
        do {
            if let data = try modern.load(key: key) {
                return data
            }
        } catch let error where Self.isMissingEntitlement(error) {
            return try legacy.load(key: key)
        }
        guard let data = try legacy.load(key: key) else { return nil }
        // The legacy copy only goes once the new one is safely written; a failed move keeps the
        // session readable and tries again on the next read.
        guard let didAdd = try? modern.add(key: key, data: data) else { return data }
        try? legacy.delete(key: key)
        return didAdd ? data : try modern.load(key: key)
    }

    func delete(key: String) throws {
        var modernError: (any Error)?
        do {
            try modern.delete(key: key)
        } catch {
            if !Self.isMissingEntitlement(error) {
                modernError = error
            }
        }
        try legacy.delete(key: key)
        if let modernError {
            throw modernError
        }
    }

    /// Moves everything still in the legacy keychain across, without waiting for each item to be
    /// read. A copy already in the data protection keychain is newer, so it is never overwritten
    /// (the stale legacy copy goes). Any failure leaves that item where it is. Returns how many moved.
    @discardableResult
    func migrateAll() -> Int {
        guard let keys = try? legacy.allKeys() else { return 0 }
        var moved = 0
        for key in keys {
            guard let data = try? legacy.load(key: key) else { continue }
            do {
                if try modern.load(key: key) == nil, try modern.add(key: key, data: data) {
                    moved += 1
                }
            } catch let error where Self.isMissingEntitlement(error) {
                return moved
            } catch {
                continue
            }
            try? legacy.delete(key: key)
        }
        return moved
    }

    static func isMissingEntitlement(_ error: any Error) -> Bool {
        (error as? KeychainError) == .unexpectedStatus(errSecMissingEntitlement)
    }
}
