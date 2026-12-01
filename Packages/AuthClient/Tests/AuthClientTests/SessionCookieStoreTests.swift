@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import Testing
import TestUtils

@Suite("SessionCookieStore")
struct SessionCookieStoreTests {
    /// A jar of this test's own: Swift Testing builds the suite once per test.
    private let cookieStorage = HTTPCookieStorage.sharedCookieStorage(forGroupContainerIdentifier: TestID.name())

    private func makeStore(keychainClient: KeychainClient = .inMemory()) -> SessionCookieStore {
        SessionCookieStore(keychainClient: keychainClient, cookieStorage: cookieStorage)
    }

    // MARK: - capture

    @Test("capture edge case: no cookies at all for the host returns nil")
    func captureNoCookiesReturnsNil() {
        let store = makeStore()
        let serverURL = makeUniqueServerURL()
        let credentials = store.capture(
            serverURL: serverURL,
            authMode: .local,
            cookieName: AuthClientConfiguration.CookieName.local,
            username: TestAccount.username
        )
        #expect(credentials == nil)
    }

    @Test("capture edge case: cookies present but none match the expected name returns nil")
    func captureNoMatchingCookieNameReturnsNil() throws {
        let store = makeStore()
        let serverURL = makeUniqueServerURL()
        let host = try #require(serverURL.host)
        let cookie = try #require(HTTPCookie(properties: [
            .name: "some-other-cookie",
            .value: TestSession.cookieValue,
            .domain: host,
            .path: "/",
        ]))
        cookieStorage.setCookie(cookie)

        let credentials = store.capture(
            serverURL: serverURL,
            authMode: .local,
            cookieName: AuthClientConfiguration.CookieName.local,
            username: TestAccount.username
        )
        #expect(credentials == nil)
    }

    @Test("capture happy path: builds credentials from the matching cookie, preserving its attributes")
    func captureBuildsMatchingCredentials() throws {
        let store = makeStore()
        let serverURL = makeUniqueServerURL()
        let host = try #require(serverURL.host)
        // The live cookie storage drops an expired cookie, so the fixed date is the far future.
        let expiresAt = Date.distantFuture
        let cookie = try #require(HTTPCookie(properties: [
            .name: AuthClientConfiguration.CookieName.local,
            .value: "s%3Aabc123",
            .domain: host,
            .path: "/",
            .expires: expiresAt,
        ]))
        cookieStorage.setCookie(cookie)

        let credentials = try #require(store.capture(
            serverURL: serverURL,
            authMode: .local,
            cookieName: AuthClientConfiguration.CookieName.local,
            username: TestAccount.username
        ))
        #expect(credentials.cookieValue == "s%3Aabc123")
        #expect(credentials.cookieDomain == host)
        #expect(credentials.cookiePath == "/")
        #expect(credentials.isCookieSecure == false)
        #expect(credentials.username == TestAccount.username)
        #expect(credentials.authMode == .local)
        #expect(credentials.expiresAt != nil)
    }

    private func credentials(serverURL: URL, value: String, username: String) throws -> SessionCredentials {
        let host = try #require(serverURL.host)
        return SessionCredentials(
            serverBaseURL: serverURL,
            authMode: .local,
            cookieName: AuthClientConfiguration.CookieName.local,
            cookieValue: value,
            cookieDomain: host,
            cookiePath: "/",
            isCookieSecure: false,
            expiresAt: nil,
            username: username
        )
    }

    @Test("install replaces the server's dated cookie with one that is never written to disk")
    func installReplacesTheDatedServerCookie() throws {
        let serverURL = makeUniqueServerURL()
        let host = try #require(serverURL.host)
        let dated = try #require(HTTPCookie(properties: [
            .name: AuthClientConfiguration.CookieName.local,
            .value: TestSession.cookieValue,
            .domain: host,
            .path: "/",
            .expires: Date.distantFuture,
        ]))
        cookieStorage.setCookie(dated)

        try makeStore().install(credentials(
            serverURL: serverURL,
            value: TestSession.cookieValue,
            username: TestAccount.username
        ))

        let installed = cookieStorage.cookies(for: serverURL)?
            .filter { $0.name == AuthClientConfiguration.CookieName.local } ?? []
        #expect(installed.count == 1)
        #expect(installed.first?.isSessionOnly == true)
    }

    // MARK: - persist / activeCredentials

    @Test("persist happy path: round-trips through the keychain and installs the cookie")
    func persistRoundTripsAndInstalls() throws {
        let keychainClient = KeychainClient.inMemory()
        let store = makeStore(keychainClient: keychainClient)
        let serverURL = makeUniqueServerURL()
        let creds = try credentials(
            serverURL: serverURL,
            value: Constants.persistedValue,
            username: TestAccount.username
        )

        try store.persist(creds)

        let loaded = try #require(store.activeCredentials())
        #expect(loaded.cookieValue == Constants.persistedValue)
        let installedCookies = try #require(cookieStorage.cookies(for: serverURL))
        #expect(installedCookies.contains { $0.value == Constants.persistedValue })
    }

    @Test("activeCredentials edge case: nothing saved returns nil")
    func activeNothingSavedReturnsNil() {
        let store = makeStore()
        #expect(store.activeCredentials() == nil)
    }

    @Test("loadStored edge case: corrupted data returns an empty set rather than throwing")
    func loadStoredCorruptedDataReturnsEmpty() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(Constants.corruptBlob.utf8))
        let store = makeStore(keychainClient: keychainClient)
        #expect(store.activeCredentials() == nil)
    }

    // MARK: - migration

    @Test("migration: a legacy single-session blob is folded into the stored set and made active")
    func migratesLegacySingleSession() throws {
        let keychainClient = KeychainClient.inMemory()
        let serverURL = makeUniqueServerURL()
        let legacy = try credentials(
            serverURL: serverURL,
            value: Constants.legacyCookieValue,
            username: TestAccount.username
        )
        try keychainClient.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        let store = makeStore(keychainClient: keychainClient)

        let active = try #require(store.activeCredentials())
        #expect(active.cookieValue == Constants.legacyCookieValue)
        #expect(store.allSessions().count == 1)
        // The legacy key is dropped so migration only happens once.
        #expect(try keychainClient.load(TestStorageKey.legacySession) == nil)
        #expect(try keychainClient.load(TestStorageKey.storedSessions) != nil)
    }

    @Test("a corrupt stored blob with no legacy session throws instead of reading as signed out")
    func corruptBlobWithoutLegacyThrows() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(Constants.corruptBlob.utf8))
        let store = makeStore(keychainClient: keychainClient)

        #expect(throws: DecodingError.self) { try store.loadStoredOrThrow() }
        #expect(
            try keychainClient.load(TestStorageKey.storedSessions) == Data(Constants.corruptBlob.utf8),
            "the blob is left as it was"
        )
    }

    @Test("a corrupt stored blob is replaced only by a valid legacy session")
    func corruptBlobWithValidLegacyMigrates() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(Constants.corruptBlob.utf8))
        let legacy = try credentials(
            serverURL: makeUniqueServerURL(),
            value: Constants.legacyCookieValue,
            username: TestAccount.username
        )
        try keychainClient.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        let store = makeStore(keychainClient: keychainClient)

        #expect(try store.loadStoredOrThrow().active?.cookieValue == Constants.legacyCookieValue)
        #expect(try keychainClient.load(TestStorageKey.legacySession) == nil)
    }

    @Test("a corrupt stored blob with a corrupt legacy session still throws")
    func corruptBlobWithCorruptLegacyThrows() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(Constants.corruptBlob.utf8))
        try keychainClient.save(TestStorageKey.legacySession, Data("also broken".utf8))

        #expect(throws: DecodingError.self) { try makeStore(keychainClient: keychainClient).loadStoredOrThrow() }
    }

    @Test("the legacy key stays when the migrated set could not be saved")
    func legacyKeptWhenSaveFails() throws {
        let inner = KeychainClient.inMemory()
        let legacy = try credentials(
            serverURL: makeUniqueServerURL(),
            value: Constants.legacyCookieValue,
            username: TestAccount.username
        )
        try inner.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        var failing = inner
        failing.save = { _, _ in throw CocoaError(.fileWriteUnknown) }
        let store = makeStore(keychainClient: failing)

        #expect(try store.loadStoredOrThrow().active?.cookieValue == Constants.legacyCookieValue)
        #expect(try inner.load(TestStorageKey.legacySession) != nil)
    }

    // MARK: - multi-account switch / remove

    @Test("two accounts coexist; setActive switches the active one and installs its cookie")
    func switchesBetweenAccounts() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let serverB = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: Constants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(serverURL: serverB, value: Constants.secondCookieValue, username: TestUser.jane)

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
            value: Constants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(serverURL: serverURL, value: Constants.secondCookieValue, username: TestUser.jane)
        try store.persist(credsA)
        try store.persist(credsB)
        let signInCookies = HTTPCookie.cookies(
            withResponseHeaderFields: [TestHTTP.setCookie: Constants.httpOnlySecondCookie],
            for: serverURL
        )
        cookieStorage.setCookies(signInCookies, for: serverURL, mainDocumentURL: nil)

        try store.setActive(id: credsA.accountID)

        #expect(cookieStorage.cookies(for: serverURL)?.map(\.value) == [Constants.firstCookieValue])
    }

    @Test("remove happy path: removing the active account returns the next remaining account and drops its cookie")
    func removeActiveReturnsNext() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let serverB = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: Constants.firstCookieValue,
            username: TestAccount.username
        )
        let credsB = try credentials(serverURL: serverB, value: Constants.secondCookieValue, username: TestUser.jane)
        try store.persist(credsA)
        try store.persist(credsB) // B active

        let next = try #require(try store.remove(id: credsB.accountID))
        #expect(next.accountID == credsA.accountID)
        #expect(store.allSessions().count == 1)
        #expect(cookieStorage.cookies(for: serverB)?.contains { $0.value == "bbb" } != true)
    }

    @Test("remove edge case: removing the last account returns nil")
    func removeLastReturnsNil() throws {
        let store = makeStore(keychainClient: .inMemory())
        let serverA = makeUniqueServerURL()
        let credsA = try credentials(
            serverURL: serverA,
            value: Constants.firstCookieValue,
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
            value: Constants.firstCookieValue,
            username: TestAccount.username
        ))

        store.clearAll()

        #expect(try keychainClient.load(TestStorageKey.storedSessions) == nil)
        #expect(cookieStorage.cookies(for: serverA)?.isEmpty ?? true)
        #expect(store.activeCredentials() == nil)
    }

    // MARK: unreadable keychain

    /// A keychain whose reads fail and whose saves and deletes are both recorded.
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
            value: Constants.firstCookieValue,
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
            value: Constants.firstCookieValue,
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
            value: Constants.firstCookieValue,
            username: TestUser.jane
        )
        other.requireSignIn = RequireSignIn()
        try store.persist(other)
        try store.persist(credentials(
            serverURL: serverURL,
            value: Constants.secondCookieValue,
            username: TestAccount.username
        ))

        let unlocked = try store.lock { $0.requireSignIn != nil }

        #expect(unlocked == [other])
        #expect(cookieStorage.cookies(for: serverURL)?.map(\.value) == [Constants.secondCookieValue])
    }
}

private enum Constants {
    static let corruptBlob = "not valid json"
    static let firstCookieValue = "aaa"
    static let legacyCookieValue = "legacy"
    static let persistedValue = "persisted-value"
    static let secondCookieValue = "bbb"
    static let httpOnlySecondCookie = "\(AuthClientConfiguration.CookieName.local)=\(secondCookieValue); Path=/; HttpOnly"
}
