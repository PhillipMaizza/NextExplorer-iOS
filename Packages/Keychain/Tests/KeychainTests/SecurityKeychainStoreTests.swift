import Foundation
@testable import Keychain
import Synchronization
import Testing
import TestUtils

@Suite("Security keychain store")
struct SecurityKeychainStoreTests {
    private func makeStore() -> SecurityKeychainStore {
        SecurityKeychainStore(configuration: .unique())
    }

    @Test("allKeys lists every key saved under the service and no others")
    func allKeysListsServiceItems() throws {
        let store = makeStore()
        let other = makeStore()
        try store.save(key: TestValue.second, data: Constants.secondPayload)
        try store.save(key: TestValue.first, data: Constants.firstPayload)
        try other.save(key: TestValue.other, data: Constants.otherPayload)
        defer {
            try? store.delete(key: TestValue.first)
            try? store.delete(key: TestValue.second)
            try? other.delete(key: TestValue.other)
        }

        #expect(try store.allKeys().sorted() == [TestValue.first, TestValue.second])
        #expect(try other.allKeys() == [TestValue.other])
    }

    @Test("allKeys of a service that holds nothing is empty rather than an error")
    func allKeysEmptyService() throws {
        #expect(try makeStore().allKeys() == [])
    }

    @Test("first saves of one key that arrive together all succeed")
    func firstSavesTogetherAllSucceed() {
        let store = makeStore()
        let failures = Mutex<[String]>([])
        for round in 0 ..< Constants.rounds {
            let key = "\(TestValue.first)-\(round)"
            defer { try? store.delete(key: key) }
            DispatchQueue.concurrentPerform(iterations: Constants.savesAtOnce) { _ in
                do {
                    try store.save(key: key, data: Constants.firstPayload)
                } catch {
                    failures.withLock { $0.append("\(error)") }
                }
            }
        }

        #expect(failures.withLock { $0 } == [])
    }

    @Test("a deleted key is no longer listed")
    func deletedKeyLeavesListing() throws {
        let store = makeStore()
        try store.save(key: TestValue.first, data: Constants.firstPayload)
        try store.save(key: TestValue.second, data: Constants.secondPayload)
        try store.delete(key: TestValue.first)
        defer { try? store.delete(key: TestValue.second) }

        #expect(try store.allKeys() == [TestValue.second])
    }
}

private enum Constants {
    static let rounds = 20
    static let savesAtOnce = 4
    static let firstPayload = Data("1".utf8)
    static let secondPayload = Data("2".utf8)
    static let otherPayload = Data("3".utf8)
}
