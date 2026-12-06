@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import Testing
import TestUtils

@Suite("SessionCookieStore")
struct SessionCookieStoreTests: SessionCookieStoreSupport {
    /// A jar of this test's own: Swift Testing builds the suite once per test.
    let cookieStorage = HTTPCookieStorage.sharedCookieStorage(forGroupContainerIdentifier: TestID.name())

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
            value: SessionCookieConstants.persistedValue,
            username: TestAccount.username
        )

        try store.persist(creds)

        let loaded = try #require(store.activeCredentials())
        #expect(loaded.cookieValue == SessionCookieConstants.persistedValue)
        let installedCookies = try #require(cookieStorage.cookies(for: serverURL))
        #expect(installedCookies.contains { $0.value == SessionCookieConstants.persistedValue })
    }

    @Test("activeCredentials edge case: nothing saved returns nil")
    func activeNothingSavedReturnsNil() {
        let store = makeStore()
        #expect(store.activeCredentials() == nil)
    }

    @Test("loadStored edge case: corrupted data returns an empty set rather than throwing")
    func loadStoredCorruptedDataReturnsEmpty() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(SessionCookieConstants.corruptBlob.utf8))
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
            value: SessionCookieConstants.legacyCookieValue,
            username: TestAccount.username
        )
        try keychainClient.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        let store = makeStore(keychainClient: keychainClient)

        let active = try #require(store.activeCredentials())
        #expect(active.cookieValue == SessionCookieConstants.legacyCookieValue)
        #expect(store.allSessions().count == 1)
        // The legacy key is dropped so migration only happens once.
        #expect(try keychainClient.load(TestStorageKey.legacySession) == nil)
        #expect(try keychainClient.load(TestStorageKey.storedSessions) != nil)
    }

    @Test("a corrupt stored blob with no legacy session throws instead of reading as signed out")
    func corruptBlobWithoutLegacyThrows() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(SessionCookieConstants.corruptBlob.utf8))
        let store = makeStore(keychainClient: keychainClient)

        #expect(throws: DecodingError.self) { try store.loadStoredOrThrow() }
        #expect(
            try keychainClient.load(TestStorageKey.storedSessions) == Data(SessionCookieConstants.corruptBlob.utf8),
            "the blob is left as it was"
        )
    }

    @Test("a corrupt stored blob is replaced only by a valid legacy session")
    func corruptBlobWithValidLegacyMigrates() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(SessionCookieConstants.corruptBlob.utf8))
        let legacy = try credentials(
            serverURL: makeUniqueServerURL(),
            value: SessionCookieConstants.legacyCookieValue,
            username: TestAccount.username
        )
        try keychainClient.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        let store = makeStore(keychainClient: keychainClient)

        #expect(try store.loadStoredOrThrow().active?.cookieValue == SessionCookieConstants.legacyCookieValue)
        #expect(try keychainClient.load(TestStorageKey.legacySession) == nil)
    }

    @Test("a corrupt stored blob with a corrupt legacy session still throws")
    func corruptBlobWithCorruptLegacyThrows() throws {
        let keychainClient = KeychainClient.inMemory()
        try keychainClient.save(TestStorageKey.storedSessions, Data(SessionCookieConstants.corruptBlob.utf8))
        try keychainClient.save(TestStorageKey.legacySession, Data("also broken".utf8))

        #expect(throws: DecodingError.self) { try makeStore(keychainClient: keychainClient).loadStoredOrThrow() }
    }

    @Test("the legacy key stays when the migrated set could not be saved")
    func legacyKeptWhenSaveFails() throws {
        let inner = KeychainClient.inMemory()
        let legacy = try credentials(
            serverURL: makeUniqueServerURL(),
            value: SessionCookieConstants.legacyCookieValue,
            username: TestAccount.username
        )
        try inner.save(TestStorageKey.legacySession, JSONEncoder().encode(legacy))
        var failing = inner
        failing.save = { _, _ in throw CocoaError(.fileWriteUnknown) }
        let store = makeStore(keychainClient: failing)

        #expect(try store.loadStoredOrThrow().active?.cookieValue == SessionCookieConstants.legacyCookieValue)
        #expect(try inner.load(TestStorageKey.legacySession) != nil)
    }
}
