import Foundation
@testable import Keychain
import Testing
import TestUtils

@Suite("KeychainClient live implementation")
struct KeychainClientTests {
    private func makeClient() -> KeychainClient {
        .live(configuration: .unique())
    }

    @Test("load returns nil for a key that was never saved")
    func loadMissingKey() throws {
        let client = makeClient()
        let loaded = try client.load("missing")
        #expect(loaded == nil)
    }

    @Test("save twice for the same key overwrites rather than duplicating")
    func saveOverwrites() throws {
        let client = makeClient()
        try client.save(TestStorageKey.session, Data(TestValue.first.utf8))
        defer { try? client.delete(TestStorageKey.session) }
        try client.save(TestStorageKey.session, Data(TestValue.second.utf8))
        let loaded = try client.load(TestStorageKey.session)
        #expect(loaded == Data(TestValue.second.utf8))
    }

    @Test("delete removes a saved item")
    func deleteRemovesItem() throws {
        let client = makeClient()
        try client.save(TestStorageKey.session, Data(TestValue.payload.utf8))
        try client.delete(TestStorageKey.session)
        let loaded = try client.load(TestStorageKey.session)
        #expect(loaded == nil)
    }

    @Test("delete on a missing key does not throw")
    func deleteMissingKeyIsNoop() throws {
        let client = makeClient()
        try client.save(Constants.keptValue, Data("value".utf8))
        defer { try? client.delete(Constants.keptValue) }

        try client.delete(Constants.missingKey)

        #expect(try client.load(Constants.missingKey) == nil)
        #expect(try client.load(Constants.keptValue) == Data("value".utf8))
    }

    @Test("edge case: empty data round-trips")
    func emptyDataRoundTrips() throws {
        let client = makeClient()
        try client.save(TestStorageKey.session, Data())
        defer { try? client.delete(TestStorageKey.session) }
        let loaded = try client.load(TestStorageKey.session)
        #expect(loaded == Data())
    }

    @Test("edge case: keys are scoped per service: the same account key in a different service does not collide")
    func keysAreScopedPerService() throws {
        let serviceA = KeychainConfiguration.unique()
        let serviceB = KeychainConfiguration.unique()
        let clientA = KeychainClient.live(configuration: serviceA)
        let clientB = KeychainClient.live(configuration: serviceB)

        try clientA.save(TestStorageKey.session, Data("a".utf8))
        defer { try? clientA.delete(TestStorageKey.session) }
        let loadedFromB = try clientB.load(TestStorageKey.session)
        #expect(loadedFromB == nil)
    }
}

private enum Constants {
    static let keptValue = "kept"
    static let missingKey = "never-saved"
}
