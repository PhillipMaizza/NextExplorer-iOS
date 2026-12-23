@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Account work boundary", .isolatedDependencies)
    struct AccountWorkBoundaryTests {
        private let credentialsB = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
        private let recorder = WipeRecorder()

        private func installWorkBoundary(
            _ deps: inout DependencyValues,
            trash: AsyncGate,
            confirmation: AsyncGate,
            accountList: AsyncGate
        ) {
            deps.filesClient.fetchTrash = { _ in
                try await trash.wait()
                return TrashListing(isEnabled: true, retentionDays: 30, items: [])
            }
            deps.authClient.me = { _ in
                try await confirmation.wait()
                return AppFixtures.userB
            }
            deps.authClient.listSessions = { [credentialsB] in
                try? await accountList.wait()
                return [credentialsB]
            }
            deps.authClient.listSessionsOrThrow = { [] }
            deps.authClient.activeAccountID = { AppFixtures.accountB }
        }

        @Test("A request the left account started never answers into the account switched to, nor its branding")
        func leftAccountAnswerNeverReachesTheNewAccount() async {
            let trash = AsyncGate()
            let confirmation = AsyncGate()
            let accountList = AsyncGate()
            let store = TestStore(
                initialState: AppFeature.State(destination: .authenticated(
                    AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
                ))
            ) {
                AppFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                installWorkBoundary(&$0, trash: trash, confirmation: confirmation, accountList: accountList)
            }

            @Shared(.inMemory(Branding.sharedKey)) var branding = Branding()
            $branding.withLock { $0 = Branding(appName: TestValue.brandName) }

            await store.send(.destination(.authenticated(.mainTab(.trash(.task))))) {
                $0.destination.modify(\.authenticated) { $0.mainTab.trash.phase = .loading }
            }
            await store.send(.activateAccount(credentialsB)) {
                $0.returnAccountID = AppFixtures.accountA
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
                $0.destination.modify(\.authenticated) { $0.mainTab.settings.$branding.withLock { $0 = Branding() } }
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [AppFixtures.summaryB] }
            }
            trash.open()
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.validated(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receiveSettingsUser(AppFixtures.serverB, AppFixtures.userB)
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(branding == Branding())
        }
    }
}
