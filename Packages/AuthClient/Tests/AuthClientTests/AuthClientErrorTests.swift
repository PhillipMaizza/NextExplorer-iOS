@testable import AuthClient
import NetworkClient
import Testing
import TestUtils

@Suite("Auth client error")
struct AuthClientErrorTests {
    @Test(
        "Only the errors that mean the server dropped the session count as a session rejection",
        arguments: [
            (error: AuthClientError.sessionExpired, rejected: true),
            (error: AuthClientError.sessionCookieMissing, rejected: true),
            (error: AuthClientError.invalidCredentials, rejected: true),
            (error: AuthClientError.server(statusCode: HTTPStatus.unauthorized.rawValue), rejected: true),
            (error: AuthClientError.server(statusCode: HTTPStatus.internalServerError.rawValue), rejected: false),
            (error: AuthClientError.network(TestFailure.offline), rejected: false),
            (error: AuthClientError.rateLimited, rejected: false),
        ]
    )
    func sessionRejection(error: AuthClientError, rejected: Bool) {
        #expect(error.isSessionRejection == rejected)
    }
}
