@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import Security
import Testing
import TestUtils

struct PendingLogoutsTests: AuthClientLiveHarness {
    let serverURL = makeUniqueServerURL()

    @Test("sign outs still owed are not overwritten while the Keychain cannot be read")
    func anUnreadableListIsLeftAlone() throws {
        let logouts = PendingLogouts(keychainClient: KeychainClient(
            save: { _, _ in Issue.record("nothing may be saved over an unread list") },
            load: { _ in throw KeychainError.unexpectedStatus(errSecInteractionNotAllowed) },
            delete: { _ in Issue.record("nothing may be deleted when the list can't be read") }
        ))
        let missed = try credentials()

        logouts.add(missed, at: MockDate.date)
        logouts.remove([missed])

        #expect(logouts.sessions(now: MockDate.date).isEmpty)
    }

    @Test("a sign out owed for more than 30 days leaves the Keychain")
    func anOldSignOutIsForgotten() throws {
        let keychain = KeychainClient.inMemory()
        let logouts = PendingLogouts(keychainClient: keychain)
        let missed = try credentials()

        logouts.add(missed, at: MockDate.date)
        #expect(logouts.sessions(now: MockDate.date.addingTimeInterval(29 * .day)) == [missed])
        #expect(logouts.sessions(now: MockDate.date.addingTimeInterval(31 * .day)).isEmpty)

        #expect(try keychain.load("pendingLogouts") == nil)
    }
}
