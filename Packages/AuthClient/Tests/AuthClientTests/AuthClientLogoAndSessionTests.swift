@testable import AuthClient
import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("AuthClient logo and session")
struct AuthClientLogoAndSessionTests: AuthClientLiveHarness {
    let serverURL = makeUniqueServerURL()

    @Test("fetchLogo returns the body of a successful answer")
    func logoBody() async throws {
        let logo = Data(TestID.name().utf8)
        let client = makeClient(cookieStorage: makeCookieStorage()) { request in
            try (logo, response(statusCode: 200, url: #require(request.url)))
        }

        #expect(try await client.fetchLogo(serverURL) == logo)
    }

    @Test("fetchLogo throws the status of a refused answer")
    func logoRefused() async {
        let client = makeClient(cookieStorage: makeCookieStorage()) { request in
            try (Data(), response(statusCode: 404, url: #require(request.url)))
        }

        await #expect(throws: AuthClientError.server(statusCode: 404)) {
            _ = try await client.fetchLogo(serverURL)
        }
    }

    @Test("useSession puts the account's cookie in the jar")
    func sessionCookie() throws {
        let jar = makeCookieStorage()
        let client = makeClient(cookieStorage: jar, handler: okHandler())
        let credentials = try credentials()

        client.useSession(credentials)

        #expect(jar.cookies(for: serverURL)?.first?.value == TestSession.loginCookieValue)
    }
}
