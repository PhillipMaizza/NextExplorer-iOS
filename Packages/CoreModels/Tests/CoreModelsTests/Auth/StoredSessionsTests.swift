@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("StoredSessions")
struct StoredSessionsTests {
    private func credentials(server: String, username: String) -> SessionCredentials {
        SessionCredentials(
            serverBaseURL: URL(string: server) ?? URL(fileURLWithPath: "/"),
            authMode: .local,
            cookieName: TestSession.cookieName,
            cookieValue: "v",
            cookieDomain: URL(string: server)?.host ?? "",
            cookiePath: "/",
            isCookieSecure: true,
            expiresAt: nil,
            username: username
        )
    }

    @Test("accountID distinguishes two users on the same server")
    func accountIDDistinguishesSameServerUsers() {
        let a = credentials(server: Constants.sessionServerURLString, username: TestAccount.username)
        let b = credentials(server: Constants.sessionServerURLString, username: TestUser.jane)
        #expect(a.accountID != b.accountID)
    }

    @Test("upsert appends a new account and makes it active")
    func upsertAppendsAndActivates() {
        var stored = StoredSessions()
        let a = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        let b = credentials(server: TestHost.secondServerURLString, username: TestUser.jane)
        stored.upsert(a)
        stored.upsert(b)
        #expect(stored.sessions.count == 2)
        #expect(stored.activeID == b.accountID)
        #expect(stored.active?.accountID == b.accountID)
    }

    @Test("upsert replaces an existing account in place rather than duplicating it")
    func upsertReplacesInPlace() {
        var stored = StoredSessions()
        let a = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        stored.upsert(a)
        var updated = a
        updated.cookieValue = Constants.newValue
        stored.upsert(updated)
        #expect(stored.sessions.count == 1)
        #expect(stored.active?.cookieValue == Constants.newValue)
    }

    @Test("An account stored in a way this version cannot read does not take the others with it")
    func oneUnreadableAccountKeepsTheRest() throws {
        let known = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        let stored = StoredSessions(
            sessions: [known, credentials(server: TestHost.secondServerURLString, username: TestUser.jane)],
            activeID: known.accountID
        )
        var object = try #require(try JSONSerialization
            .jsonObject(with: JSONEncoder().encode(stored)) as? [String: Any])
        var rows = try #require(object["sessions"] as? [[String: Any]])
        rows[1]["authMode"] = Constants.newValue
        object["sessions"] = rows

        let read = try JSONDecoder().decode(StoredSessions.self, from: JSONSerialization.data(withJSONObject: object))
        #expect(read.sessions == [known])

        rows[0]["authMode"] = Constants.newValue
        object["sessions"] = rows
        let unreadable = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(StoredSessions.self, from: unreadable) }
    }

    @Test("removing the active account promotes the first remaining account")
    func removeActivePromotesNext() {
        var stored = StoredSessions()
        let a = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        let b = credentials(server: TestHost.secondServerURLString, username: TestUser.jane)
        stored.upsert(a)
        stored.upsert(b) // b active
        stored.remove(id: b.accountID)
        #expect(stored.sessions.count == 1)
        #expect(stored.activeID == a.accountID)
    }

    @Test("removing the last account leaves no active account")
    func removeLastClearsActive() {
        var stored = StoredSessions()
        let a = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        stored.upsert(a)
        stored.remove(id: a.accountID)
        #expect(stored.sessions.isEmpty)
        #expect(stored.activeID == nil)
        #expect(stored.active == nil)
    }

    @Test("removing a non-active account leaves the active one unchanged")
    func removeNonActiveKeepsActive() {
        var stored = StoredSessions()
        let a = credentials(server: TestHost.firstServerURLString, username: TestAccount.username)
        let b = credentials(server: TestHost.secondServerURLString, username: TestUser.jane)
        stored.upsert(a)
        stored.upsert(b) // b active
        stored.remove(id: a.accountID)
        #expect(stored.activeID == b.accountID)
    }
}

private enum Constants {
    static let newValue = "new-value"
    static let sessionServerURLString = "https://s.example.com"
}
