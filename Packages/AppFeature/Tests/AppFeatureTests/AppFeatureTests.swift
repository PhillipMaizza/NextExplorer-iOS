@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AppFeature routing", .isolatedDependencies)
    struct AppFeatureTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        @Test("A valid restored session is shown at once, then confirmed with the server and scoped to its downloads")
        func restoresSessionOnLaunch() async {
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore {
                $0.authClient.restoreSession = { [credentialsA] in credentialsA }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    return AppFixtures.userA
                }
                $0.authClient.listSessions = { [credentialsA] in
                    try? await accountList.wait()
                    return [credentialsA]
                }
                $0.authClient.activeAccountID = { AppFixtures.accountA }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryA] }
            }
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = AppFixtures.validated(AppFixtures.serverA, AppFixtures.userA)
            }
            await store.receiveSettingsUser(AppFixtures.serverA, AppFixtures.userA)
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(recorder.events.value.isEmpty, "a valid session wipes nothing")
        }

        @Test(
            "A restored session the server rejects, with no other account, falls back to login and wipes the account then everything"
        )
        func restoredSessionRejectedFallsBackToLogin() async {
            let confirmation = AsyncGate()
            let store = makeStore {
                $0.authClient.restoreSession = { [credentialsA] in credentialsA }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    throw AuthClientError.sessionExpired
                }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
            }
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse)
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.accountRemoved(AppFixtures.accountA)] + WipeRecorder
                    .accountWipe(AppFixtures.accountA) + WipeRecorder.fullTeardown
            )
        }

        @Test("A network failure validating a restored session keeps the optimistic session and wipes nothing")
        func networkFailureValidatingKeepsOptimisticSession() async {
            let confirmation = AsyncGate()
            let store = makeStore {
                $0.authClient.restoreSession = { [credentialsA] in credentialsA }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    throw AuthClientError.network(TestFailure.offline)
                }
                $0.authClient.removeAccount = { _ in
                    Issue.record("an unreachable server does not prove the session is gone")
                    return nil
                }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
            }
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse)

            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        @Test("Without a connection the restored account lists its own saved files folder")
        func offlineRestoreUsesTheRecordedSavedFilesFolder() async {
            let confirmation = AsyncGate()
            let store = makeStore {
                $0.authClient.restoreSession = { [credentialsA] in credentialsA }
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    throw AuthClientError.network(TestFailure.offline)
                }
                $0.localDownloadStore.ownerScope = { [credentialsA] accountID in
                    accountID == credentialsA.accountID ? AppFixtures.downloadScopeA : nil
                }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = AppFixtures.optimistic(AppFixtures.serverA, username: TestUser.alice)
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
            }
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse)

            await store.finish()
        }

        @Test("No stored session stays on the login flow")
        func noStoredSessionStaysUnauthenticated() async {
            let store = makeStore {
                $0.authClient.restoreSession = { nil }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        @Test(
            "Switching to another account remounts the authenticated UI, stops the left account's offline work and wipes no cache"
        )
        func switchingAccountRemountsWithoutClearingCache() async {
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.me = { _ in
                    try await confirmation.wait()
                    return AppFixtures.userB
                }
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    return []
                }
                $0.authClient.listSessionsOrThrow = { [credentialsA, credentialsB] in [credentialsA, credentialsB] }
            }

            await store.send(.destination(.authenticated(.delegate(.activeAccountChanged(credentialsB)))))
            await store.receive(\.activateAccount) {
                $0.returnAccountID = AppFixtures.accountA
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.validated(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receiveSettingsUser(AppFixtures.serverB, AppFixtures.userB)
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.thumbnailMemoryCleared] + WipeRecorder.prune(
                    origins: [AppFixtures.originA, AppFixtures.originB], accounts: [
                        AppFixtures.accountA,
                        AppFixtures.accountB,
                    ]
                ),
                "both accounts keep their caches, only what belongs to no remaining account is pruned"
            )
        }
    }
}
