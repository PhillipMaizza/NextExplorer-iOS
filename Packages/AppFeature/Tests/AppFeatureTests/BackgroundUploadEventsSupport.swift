@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import Foundation
import ShareUploads
import Testing
import TestUtils

extension BackgroundUploadEventsTests {
    func credentials(username: String) -> SessionCredentials {
        SessionCredentials(
            serverBaseURL: server, authMode: .local, cookieName: TestSession.cookieName,
            cookieValue: TestSession.cookieValue,
            cookieDomain: TestHost.server, cookiePath: "/", isCookieSecure: true, expiresAt: nil, username: username
        )
    }

    func authClient(
        active: String?, sessions: [SessionCredentials], me: @escaping @Sendable (URL) async throws -> User
    ) -> AuthClient {
        var client = AuthClient()
        client.me = me
        client.listSessions = { sessions }
        client.activeAccountID = { active }
        return client
    }

    func shareUploads(
        flagged: Set<String>,
        cleared: LockIsolated<[String]>,
        retried: LockIsolated<[SessionCredentials]> = LockIsolated([])
    ) -> ShareUploadsClient {
        var client = ShareUploadsClient.testValue
        client.accountsNeedingSignIn = { flagged }
        client.clearNeedsSignIn = { id in cleared.withValue { $0.append(id) } }
        client.retryRefused = { credentials in
            retried.withValue { $0.append(credentials) }
            return 1
        }
        return client
    }
}
