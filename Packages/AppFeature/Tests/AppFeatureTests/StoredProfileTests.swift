@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Stored profile", .isolatedDependencies)
    struct StoredProfileTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        enum Opening {
            case launch
            case accountSwitch

            var action: AppFeature.Action {
                switch self {
                case .launch: .sessionRestoreResponse(administrator)
                case .accountSwitch: .activateAccount(administrator)
                }
            }
        }

        private nonisolated static var administrator: SessionCredentials {
            var credentials = AppFixtures.credentials(AppFixtures.serverA, TestUser.alice)
            credentials.displayName = TestAccount.fullName
            credentials.email = TestAccount.email
            credentials.isAdmin = true
            return credentials
        }

        @Test(
            "Without a connection, an administrator keeps the name, email and admin pages stored at sign in",
            arguments: [
                Opening.launch,
                .accountSwitch,
            ]
        )
        func theStoredProfileShowsBeforeTheServerAnswers(opening: Opening) async {
            let store = Store(initialState: AppFeature.State()) {
                AppFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                $0.authClient.me = { _ in throw AuthClientError.network(TestFailure.serverDown) }
                $0.authClient.listSessions = { [] }
            }

            await store.send(opening.action).finish()

            guard case let .authenticated(session) = store.state.destination else {
                Issue.record("The stored session did not open")
                return
            }
            #expect(session.user == User(
                id: "",
                username: TestUser.alice,
                email: TestAccount.email,
                displayName: TestAccount.fullName,
                roles: [UserRole.admin]
            ))
        }
    }
}
