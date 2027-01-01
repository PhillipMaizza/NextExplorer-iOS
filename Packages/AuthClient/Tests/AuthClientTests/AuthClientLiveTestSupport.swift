@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import NetworkClient
import Testing
import TestUtils

func makeUniqueServerURL() -> URL {
    URL(string: "http://\(TestID.name()).invalid:3000") ?? URL(fileURLWithPath: "/")
}

/// Fixtures shared by the AuthClient live suites. Each test gets its own cookie jar, so no cookie
/// leaks between tests running in parallel or into the next run.
protocol AuthClientLiveHarness {
    var serverURL: URL { get }
}

extension AuthClientLiveHarness {
    func makeCookieStorage() -> HTTPCookieStorage {
        .sharedCookieStorage(forGroupContainerIdentifier: TestID.name())
    }

    func makeClient(
        cookieStorage: HTTPCookieStorage,
        keychainClient: KeychainClient = .inMemory(),
        handler: @escaping @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)
    ) -> AuthClient {
        var networkClient = NetworkClient()
        networkClient.send = handler
        return .live(
            networkClient: networkClient,
            keychainClient: keychainClient,
            cookieStorage: cookieStorage
        )
    }

    func response(statusCode: Int, url: URL) throws -> HTTPURLResponse {
        try #require(HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil))
    }

    func signInResponse(url: URL, cookieValue: String) throws -> HTTPURLResponse {
        try #require(HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: nil,
            headerFields: [
                TestHTTP
                    .setCookie: "\(AuthClientConfiguration.CookieName.local)=\(cookieValue); Path=/; HttpOnly",
            ]
        ))
    }

    func credentials() throws -> SessionCredentials {
        try SessionCredentials(
            serverBaseURL: serverURL,
            authMode: .local,
            cookieName: AuthClientConfiguration.CookieName.local,
            cookieValue: TestSession.loginCookieValue,
            cookieDomain: #require(serverURL.host),
            cookiePath: "/",
            isCookieSecure: false,
            expiresAt: nil,
            username: TestAccount.username
        )
    }

    func okHandler() -> @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse) {
        { request in
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil))
            return (Data(), response)
        }
    }
}

/// What a fake network or keychain was handed, safe to write from its closures.
final class Recorded<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [Value] = []

    var values: [Value] {
        lock.withLock { stored }
    }

    func add(_ value: Value) {
        lock.withLock { stored.append(value) }
    }
}

final class LockedBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Value

    init(_ value: Value) {
        stored = value
    }

    var value: Value {
        lock.withLock { stored }
    }

    func set(_ value: Value) {
        lock.withLock { stored = value }
    }
}
