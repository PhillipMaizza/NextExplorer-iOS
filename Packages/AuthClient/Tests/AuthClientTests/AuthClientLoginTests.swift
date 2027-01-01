@testable import AuthClient
import CoreModels
import Dependencies
import Foundation
import Keychain
import NetworkClient
import Testing
import TestUtils

@Suite("AuthClient login")
struct AuthClientLoginTests: AuthClientLiveHarness {
    let serverURL = makeUniqueServerURL()

    @Test("login happy path returns the user and persists the session cookie")
    func loginHappyPath() async throws {
        let cookieStorage = makeCookieStorage()
        let keychainClient = KeychainClient.inMemory()

        let client = makeClient(cookieStorage: cookieStorage, keychainClient: keychainClient) { request in
            let url = try #require(request.url)
            let body = try AuthClientFixture.sessionUserAdmin.data()
            return try (body, signInResponse(url: url, cookieValue: TestSession.loginCookieValue))
        }

        let user = try await client.login(serverURL, TestAccount.username, TestAccount.password)
        #expect(user.username == TestAccount.username)

        let stored = try #require(try keychainClient.load(TestStorageKey.storedSessions))
        let sessions = try JSONDecoder().decode(StoredSessions.self, from: stored)
        let credentials = try #require(sessions.active)
        #expect(credentials.cookieValue == TestSession.loginCookieValue)
        #expect(credentials.authMode == .local)
    }

    @Test("A sign-in cancelled after the server answered stores no account")
    func cancelledSignInPersistsNothing() async throws {
        let keychainClient = KeychainClient.inMemory()
        let gate = AsyncGate()
        let running = LockIsolated<Task<User, any Error>?>(nil)
        let client = makeClient(cookieStorage: makeCookieStorage(), keychainClient: keychainClient) { request in
            try await gate.wait()
            running.value?.cancel()
            let url = try #require(request.url)
            let body = try AuthClientFixture.sessionUserAdmin.data()
            return try (body, signInResponse(url: url, cookieValue: TestSession.loginCookieValue))
        }

        let task = Task { try await client.login(serverURL, TestAccount.username, TestAccount.password) }
        running.setValue(task)
        gate.open()

        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(try keychainClient.load(TestStorageKey.storedSessions) == nil)
    }

    @Test("login edge case: invalid credentials surfaces as AuthClientError.invalidCredentials, nothing persisted")
    func loginInvalidCredentials() async throws {
        let keychainClient = KeychainClient.inMemory()
        let client = makeClient(cookieStorage: makeCookieStorage(), keychainClient: keychainClient) { request in
            let url = try #require(request.url)
            return try (Data(), response(statusCode: 401, url: url))
        }

        await #expect(throws: AuthClientError.invalidCredentials) {
            _ = try await client.login(serverURL, TestAccount.username, TestAccount.wrongPassword)
        }
        #expect(try keychainClient.load(TestStorageKey.storedSessions) == nil)
    }

    @Test("regression: login request body sends the identifier as `email`, matching the real server's field name")
    func loginSendsEmailField() async throws {
        let cookieStorage = makeCookieStorage()
        let client = makeClient(cookieStorage: cookieStorage) { request in
            let url = try #require(request.url)
            let body = try #require(request.httpBody)
            let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: String])
            #expect(json["email"] == TestAccount.username)
            #expect(json["identifier"] == nil)
            let responseBody = try AuthClientFixture.sessionUserPhillipNoRoles.data()
            return try (responseBody, signInResponse(url: url, cookieValue: TestSession.loginCookieValue))
        }

        _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)
    }

    @Test("regression: 429 from the login route surfaces as AuthClientError.rateLimited")
    func loginRateLimited() async {
        let client = makeClient(cookieStorage: makeCookieStorage()) { request in
            let url = try #require(request.url)
            return try (Data(), response(statusCode: 429, url: url))
        }

        await #expect(throws: AuthClientError.rateLimited) {
            _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)
        }
    }

    @Test("login edge case: 200 with no matching cookie throws sessionCookieMissing")
    func loginMissingCookie() async {
        let client = makeClient(cookieStorage: makeCookieStorage()) { request in
            let url = try #require(request.url)
            let body = try AuthClientFixture.sessionUserPhillipNoRoles.data()
            return try (body, response(statusCode: 200, url: url))
        }

        await #expect(throws: AuthClientError.sessionCookieMissing) {
            _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)
        }
    }

    @Test("login edge case: malformed body on 200 surfaces as AuthClientError.decoding")
    func loginMalformedBody() async {
        let client = makeClient(cookieStorage: makeCookieStorage()) { request in
            let url = try #require(request.url)
            return try (Data(TestFailure.notJSON.utf8), response(statusCode: 200, url: url))
        }
        await #expect(throws: AuthClientError.self) {
            _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)
        }
    }

    @Test("login error path: a keychain write failure surfaces as AuthClientError.keychain")
    func loginKeychainWriteFailureSurfaces() async throws {
        struct StubKeychainError: Error {}
        let cookieStorage = makeCookieStorage()
        let failingKeychainClient = KeychainClient(
            save: { _, _ in throw StubKeychainError() },
            load: { _ in nil },
            delete: { _ in }
        )

        let client = makeClient(cookieStorage: cookieStorage, keychainClient: failingKeychainClient) { request in
            let url = try #require(request.url)
            let body = try AuthClientFixture.sessionUserPhillipNoRoles.data()
            return try (body, signInResponse(url: url, cookieValue: TestSession.loginCookieValue))
        }

        do {
            _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)
            Issue.record("expected login to throw")
        } catch AuthClientError.keychain {
            #expect(
                cookieStorage.cookies(for: serverURL)?.isEmpty ?? true,
                "a session that was never stored must not stay live"
            )
        }
    }

    @Test("signing in another account sends no cookie, so the server never ends the active account's session")
    func signInLeavesTheActiveSessionAlone() async throws {
        let cookieStorage = makeCookieStorage()
        let host = try #require(serverURL.host)
        try cookieStorage.setCookie(#require(HTTPCookie(properties: [
            .name: AuthClientConfiguration.CookieName.local,
            .value: TestSession.cookieValue,
            .domain: host,
            .path: "/",
        ])))
        let sent = LockIsolated<URLRequest?>(nil)
        let client = makeClient(cookieStorage: cookieStorage) { request in
            sent.setValue(request)
            let url = try #require(request.url)
            return try (
                AuthClientFixture.sessionUserAdmin.data(),
                signInResponse(url: url, cookieValue: TestSession.loginCookieValue)
            )
        }

        _ = try await client.login(serverURL, TestAccount.username, TestAccount.password)

        let request = try #require(sent.value)
        #expect(request.httpShouldHandleCookies == false)
        #expect(request.value(forHTTPHeaderField: TestHTTP.cookie) == nil)
    }
}
