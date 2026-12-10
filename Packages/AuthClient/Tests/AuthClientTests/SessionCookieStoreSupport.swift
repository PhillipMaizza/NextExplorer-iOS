@testable import AuthClient
import CoreModels
import Foundation
import Keychain
import Testing
import TestUtils

protocol SessionCookieStoreSupport {
    var cookieStorage: HTTPCookieStorage { get }
}

enum SessionCookieConstants {
    static let corruptBlob = "not valid json"
    static let firstCookieValue = "aaa"
    static let legacyCookieValue = "legacy"
    static let persistedValue = "persisted-value"
    static let secondCookieValue = "bbb"
    static let httpOnlySecondCookie = "\(AuthClientConfiguration.CookieName.local)=\(secondCookieValue); Path=/; HttpOnly"
}

extension SessionCookieStoreSupport {
    func makeStore(keychainClient: KeychainClient = .inMemory()) -> SessionCookieStore {
        SessionCookieStore(keychainClient: keychainClient, cookieStorage: cookieStorage)
    }

    func credentials(serverURL: URL, value: String, username: String) throws -> SessionCredentials {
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
}
