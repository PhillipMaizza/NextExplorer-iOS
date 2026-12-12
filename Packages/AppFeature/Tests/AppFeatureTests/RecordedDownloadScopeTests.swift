@testable import AppFeature
import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Recorded download scope", .isolatedDependencies)
    struct RecordedDownloadScopeTests {
        private let accountA = SessionCredentials.accountID(
            serverURL: AppFixtures.serverA,
            username: AppFixtures.userA.username
        )

        private func makeStore(scope: String) -> TestStore<AppFeature.State, AppFeature.Action> {
            let state = AppFeature.State(destination: AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA))
            state.$downloadScope.withLock { $0 = scope }
            return TestStore(initialState: state) { AppFeature() }
        }

        @Test("The saved files folder read from disk is used while the server has not confirmed one")
        func theRecordedScopeFillsAnEmptyScope() async {
            let store = makeStore(scope: "")

            await store.send(.recordedDownloadScopeLoaded(scope: AppFixtures.downloadScopeA, accountID: accountA)) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
            }
        }

        @Test("A scope the server already confirmed is never overwritten by the recorded one")
        func aConfirmedScopeWins() async {
            let store = makeStore(scope: AppFixtures.downloadScopeB)

            await store.send(.recordedDownloadScopeLoaded(scope: AppFixtures.downloadScopeA, accountID: accountA))
        }

        @Test("A recorded scope that arrives for an account that is no longer active is dropped")
        func aScopeForAnotherAccountIsDropped() async {
            let store = makeStore(scope: "")

            await store.send(.recordedDownloadScopeLoaded(scope: AppFixtures.downloadScopeA, accountID: "someone-else"))
        }
    }
}
