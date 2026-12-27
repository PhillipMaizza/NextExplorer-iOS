import Foundation
@testable import Keychain
import Testing
import TestUtils

@Suite("Keychain migration beside a save")
struct MigrationRaceTests {
    enum Move: CaseIterable {
        case sharedGroupLoad, sharedGroupAll, macLoad, macAll
    }

    @Test("An old copy never replaces an item saved while it moves", arguments: Move.allCases)
    func anOldCopyNeverReplacesANewerItem(move: Move) throws {
        let newer = Data(TestValue.newer.utf8)
        let current = FakeKeychainStore()
        let old = FakeKeychainStore(items: [TestStorageKey.session: Data(TestValue.outdated.utf8)])
        let racing = SavedMeanwhileStore(base: current, newer: newer)
        let shared = SharedGroupKeychainStore(shared: racing, anyGroup: old, previousGroup: old)
        let mac = MacKeychainStore(modern: racing, legacy: old)

        let read: Data? = switch move {
        case .sharedGroupLoad: try shared.load(key: TestStorageKey.session)
        case .sharedGroupAll: shared.migrateAll() == 0 ? newer : nil
        case .macLoad: try mac.load(key: TestStorageKey.session)
        case .macAll: mac.migrateAll() == 0 ? newer : nil
        }

        #expect(current.contents[TestStorageKey.session] == newer)
        #expect(read == newer)
    }
}

private struct SavedMeanwhileStore: KeychainStore {
    let base: FakeKeychainStore
    let newer: Data

    func save(key: String, data: Data) throws {
        try base.save(key: key, data: data)
    }

    func add(key: String, data: Data) throws -> Bool {
        try base.save(key: key, data: newer)
        return try base.add(key: key, data: data)
    }

    func load(key: String) throws -> Data? {
        if let data = try base.load(key: key) {
            return data
        }
        try base.save(key: key, data: newer)
        return nil
    }

    func delete(key: String) throws {
        try base.delete(key: key)
    }
}
