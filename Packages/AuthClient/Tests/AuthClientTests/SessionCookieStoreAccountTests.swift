@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import Testing
import TestUtils

@Suite("SessionCookieStore accounts and locking")
struct SessionCookieStoreAccountTests: SessionCookieStoreSupport {
    let cookieStorage = HTTPCookieStorage.sharedCookieStorage(forGroupContainerIdentifier: TestID.name())

    // MARK: - multi-account switch / remove

    @Test("two accounts coexist; setActive switches the active one and installs its cookie")
    func switchesBetweenAccounts() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let serverB = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(
            serverURL: serverB,
            value: SessionCookieConstants.secondCookieValue,
            username: TestUser.jane
        )

        try store.persist(credsA)
        try store.persist(credsB)
        #expect(store.allSessions().count == 2)
        #expect(store.activeCredentials()?.accountID == credsB.accountID)

        let switched = try #require(try store.setActive(id: credsA.accountID))
        #expect(switched.accountID == credsA.accountID)
        #expect(store.activeCredentials()?.accountID == credsA.accountID)
        #expect(cookieStorage.cookies(for: serverA)?.contains { $0.value == "aaa" } == true)
    }

    @Test("switching between two users of one server replaces the HttpOnly cookie the last sign in left")
    func switchOnOneServerReplacesTheSignInCookie() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverURL = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverURL,
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(
            serverURL: serverURL,
            value: SessionCookieConstants.secondCookieValue,
            username: TestUser.jane
        )
        try store.persist(credsA)
        try store.persist(credsB)
        let signInCookies = HTTPCookie.cookies(
            withResponseHeaderFields: [TestHTTP.setCookie: SessionCookieConstants.httpOnlySecondCookie],
            for: serverURL
        )
        cookieStorage.setCookies(signInCookies, for: serverURL, mainDocumentURL: nil)

        try store.setActive(id: credsA.accountID)

        #expect(cookieStorage.cookies(for: serverURL)?.map(\.value) == [SessionCookieConstants.firstCookieValue])
    }

    @Test("remove happy path: removing the active account returns the next remaining account and drops its cookie")
    func removeActiveReturnsNext() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let serverB = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(
            serverURL: serverB,
            value: SessionCookieConstants.secondCookieValue,
            username: TestUser.jane
        )
        try store.persist(credsA)
        try store.persist(credsB)

        let next = try #require(try store.remove(id: credsB.accountID))
        #expect(next.accountID == credsA.accountID)
        #expect(store.allSessions().count == 1)
        #expect(cookieStorage.cookies(for: serverB)?.contains { $0.value == "bbb" } != true)
    }

    @Test("a keychain write that fails stops a switch or a removal and leaves cookies and the stored set alone")
    func failedSaveLeavesTheSetAlone() throws {
        let inner = KeychainClient.inMemory()
        let serverA = makeUniqueServerURL()
        let serverB = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA, value: SessionCookieConstants.firstCookieValue, username: TestAccount.username
        )
        let credsB = try credentials(
            serverURL: serverB, value: SessionCookieConstants.secondCookieValue, username: TestUser.jane
        )
        let healthy = makeStore(keychainClient: inner)
        try healthy.persist(credsA)
        try healthy.persist(credsB)
        var failing = inner
        failing.save = { _, _ in throw CocoaError(.fileWriteUnknown) }
        let store = makeStore(keychainClient: failing)

        #expect(throws: (any Error).self) { try store.setActive(id: credsA.accountID) }
        #expect(throws: (any Error).self) { try store.remove(id: credsB.accountID) }
        #expect(throws: (any Error).self) { try store.clearActive() }

        #expect(healthy.activeCredentials()?.accountID == credsB.accountID)
        #expect(healthy.allSessions().count == 2)
        #expect(cookieStorage.cookies(for: serverB)?.contains { $0.value == "bbb" } == true)
    }

    @Test("remove edge case: removing the last account returns nil")
    func removeLastReturnsNil() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )
        try store.persist(credsA)

        #expect(try store.remove(id: credsA.accountID) == nil)
        #expect(store.allSessions().isEmpty)
    }

    // MARK: - clearAll

    @Test("clearAll removes the stored set and every account's cookies")
    func clearAllRemovesEverything() throws {
        let keychainClient = KeychainClient.inMemory()
        let store = makeStore(keychainClient: keychainClient)
        let serverA = makeUniqueServerURL()
        try store.persist(credentials(
            serverURL: serverA,
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        ))

        store.clearAll()

        #expect(try keychainClient.load(TestStorageKey.storedSessions) == nil)
        #expect(cookieStorage.cookies(for: serverA)?.isEmpty ?? true)
        #expect(store.activeCredentials() == nil)
    }

    // MARK: unreadable keychain

    private func unreadableKeychain(writes: Recorded<String>) -> KeychainClient {
        KeychainClient(
            save: { key, _ in writes.add(key) },
            load: { _ in throw KeychainError.unexpectedStatus(errSecInteractionNotAllowed) },
            delete: { key in writes.add(key) }
        )
    }

    @Test("an unreadable keychain refuses every change instead of saving over the accounts it could not see")
    func unreadableKeychainRefusesChanges() throws {
        let writes = Recorded<String>()
        let store = makeStore(keychainClient: unreadableKeychain(writes: writes))
        let credentials = try credentials(
            serverURL: makeUniqueServerURL(),
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )

        #expect(throws: KeychainError.self) {
            try store.persist(credentials)
        }
        #expect(throws: KeychainError.self) {
            try store.setActive(id: credentials.accountID)
        }
        #expect(throws: KeychainError.self) {
            try store.remove(id: credentials.accountID)
        }
        #expect(throws: KeychainError.self) {
            try store.clearActive()
        }
        #expect(writes.values.isEmpty)
    }

    @Test("clearAll with an unreadable keychain still drops every session cookie")
    func clearAllUnreadableDropsEveryCookie() throws {
        let store = SessionCookieStore(
            keychainClient: unreadableKeychain(writes: Recorded<String>()),
            cookieStorage: cookieStorage
        )
        let credentials = try credentials(
            serverURL: makeUniqueServerURL(),
            value: SessionCookieConstants.firstCookieValue,
            username: TestAccount.username
        )
        store.install(credentials)
        #expect(cookieStorage.cookies?.isEmpty == false)

        store.clearAll()

        #expect(cookieStorage.cookies?.isEmpty ?? true)
    }

    // MARK: - lock

    @Test("Locking keeps the policy in the keychain, drops the cookie and never installs it again")
    func lockDropsTheCookie() throws {
        let keychainClient = KeychainClient.inMemory()
        let store = makeStore(keychainClient: keychainClient)
        let serverURL = makeUniqueServerURL()
        var session = try credentials(
            serverURL: serverURL,
            value: TestSession.cookieValue,
            username: TestAccount.username
        )
        session.requireSignIn = RequireSignIn()
        try store.persist(session)

        let unlocked = try store.lock { $0.requireSignIn != nil }

        #expect(unlocked == [session])
        #expect(cookieStorage.cookies(for: serverURL)?.isEmpty ?? true)
        let stored = try #require(makeStore(keychainClient: keychainClient).activeCredentials())
        #expect(stored.isLocked)
        #expect(stored.cookieValue.isEmpty)
        #expect(stored.requireSignIn == RequireSignIn())
        store.install(stored)
        #expect(cookieStorage.cookies(for: serverURL)?.isEmpty ?? true)
    }

    @Test("Locking another account on the active account's server keeps the active cookie")
    func lockKeepsTheActiveCookieOnTheSameServer() throws {
        let store = makeStore()
        let serverURL = makeUniqueServerURL()
        var other = try credentials(
            serverURL: serverURL,
            value: SessionCookieConstants.firstCookieValue,
            username: TestUser.jane
        )
        other.requireSignIn = RequireSignIn()
        try store.persist(other)
        try store.persist(credentials(
            serverURL: serverURL,
            value: SessionCookieConstants.secondCookieValue,
            username: TestAccount.username
        ))

        let unlocked = try store.lock { $0.requireSignIn != nil }

        #expect(unlocked == [other])
        #expect(cookieStorage.cookies(for: serverURL)?.map(\.value) == [SessionCookieConstants.secondCookieValue])
    }
}
