@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AppFeature session expiry", .isolatedDependencies)
    struct AppSessionExpiryTests: AppRoutingSuite {
        let recorder = WipeRecorder()

        private func installFallThrough(_ deps: inout DependencyValues, confirmation: AsyncGate) {
            deps.authClient.clearActiveSession = { [recorder, credentialsB] in
                recorder.record(.activeSessionCleared)
                return credentialsB
            }
            deps.authClient.listSessionsOrThrow = { [credentialsB] in [credentialsB] }
            deps.authClient.me = { url in
                if url == AppFixtures.serverA {
                    throw AuthClientError.sessionExpired
                }
                try await confirmation.wait()
                return AppFixtures.userB
            }
        }

        private func expectExpiredAccountWipedTwice() {
            let expiredAccountWipe: [WipeRecorder.Event] = [
                .thumbnailMemoryCleared,
                .directoryAccountCleared(AppFixtures.accountA),
                .previewAccountCleared(AppFixtures.accountA),
                .offlineAccountCleared(AppFixtures.accountA),
                .uploadThumbnailsAccountCleared(AppFixtures.accountA),
            ]
            #expect(
                recorder.events.value == [.activeSessionCleared] + expiredAccountWipe + [.thumbnailMemoryCleared]
                    + expiredAccountWipe,
                "the expired account is wiped on expiry and again by the second pass, the next account's caches stay"
            )
        }

        @Test(
            "A mid session 401 with another account signed in wipes only the expired account, twice, and switches to the next"
        )
        func midSessionExpiryFallsThroughToNextAccount() async {
            let json = JSONCacheStore.inMemory()
            json.bound(to: AppFixtures.accountA).write(key: TestCacheKey.favorites, data: Data("a".utf8))
            json.bound(to: AppFixtures.accountB).write(key: TestCacheKey.favorites, data: Data("b".utf8))
            let pending = PendingAccountWipes.inMemory()
            let confirmation = AsyncGate()
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.pendingAccountWipes = pending
                installFallThrough(&$0, confirmation: confirmation)
                $0.jsonCacheStore = json
            }
            store.state.$sessionDidExpire.withLock { $0 = true }

            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }
            await store.receive(\.sessionExpiryConfirmed)
            await store.receive(\.activeAccountTornDown)
            await store.receive(\.activateAccount) {
                $0.returnAccountID = AppFixtures.accountA
                $0.destination = AppFixtures.optimistic(AppFixtures.serverB, username: TestUser.bob)
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await store.receive(\.accountsRefreshed)
            confirmation.open()
            await store.receive(\.sessionValidationResponse) {
                $0.returnAccountID = nil
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.destination = AppFixtures.confirmed(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(json.bound(to: AppFixtures.accountA).read(key: TestCacheKey.favorites) == nil)
            #expect(json.bound(to: AppFixtures.accountB).read(key: TestCacheKey.favorites) != nil)
            expectExpiredAccountWipedTwice()
            #expect(pending.accounts().isEmpty)
        }

        @Test("A mid session 401 with no other account drops to the login flow and wipes the account then everything")
        func midSessionExpiryDropsToLogin() async {
            let store = makeStore(authenticated(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.me = { _ in throw AuthClientError.sessionExpired }
            }
            store.state.$sessionDidExpire.withLock { $0 = true }

            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }
            await store.receive(\.sessionExpiryConfirmed)
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.activeSessionCleared] + WipeRecorder
                    .accountWipe(AppFixtures.accountA) + WipeRecorder.fullTeardown
            )
        }

        @Test("sessionExpiryDetected while already signed out only resets the flag and asks the server nothing")
        func expiryWhileUnauthenticatedIsANoOp() async {
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init()))) {
                $0.authClient.me = { _ in
                    Issue.record("there is no session to check")
                    return AppFixtures.userA
                }
            }
            store.state.$sessionDidExpire.withLock { $0 = true }

            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }

            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        @Test("Buy me a coffee opens the tip jar with no account signed in, and a tip closes it")
        func tipJarOpensWithoutASessionAndClosesOnTip() async {
            let store = makeStore()

            await store.send(.tipJarRequested) {
                $0.tipJar = TipJarFeature.State()
            }
            await store.send(.tipJar(.presented(.delegate(.tipped)))) {
                $0.tipJar = nil
            }
        }
    }
}
