@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Require sign in when the lock can't be saved", .isolatedDependencies)
    struct AppLockUnsavedTests: AppLockSuite {
        let recorder = WipeRecorder()
        let ended = LockIsolated<[String]>([])
        let accountList = AsyncGate()

        private var unsavedState: AppFeature.State {
            var state = AppFeature.State(destination: .locked(LockFeature.State(account: lockedSummaryA)))
            state.$accounts.withLock { $0 = [AccountSummary(policyA, isActive: true)] }
            state.unsavedLocks = [AppFixtures.accountA]
            return state
        }

        @Test("Opening an account whose lock could not be saved shows the lock again, not its files")
        func reopeningStaysLocked() async {
            let store = makeStore(signedInWithPolicy(), sessions: [policyA]) {
                $0.authClient.lockSessions = { _ in throw AuthClientError.network(TestSession.cookieValue) }
            }

            await store.send(.appLeft) { $0.leftAt = LockFixture.leftAt }
            store.dependencies.date = .constant(LockFixture.longAway)
            await store.send(.appReturned) { $0.leftAt = nil }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            await store.receive(\.lockFailed) { $0.unsavedLocks = [AppFixtures.accountA] }

            await store.send(.activateAccount(policyA))
            await store.receive(\.lockShown)
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(ended.value.isEmpty)
        }

        @Test("The next time the app is left, a lock that could not be saved is saved and its session ends")
        func leavingRetriesTheLock() async {
            let store = makeStore(unsavedState)

            await store.send(.appLeft) { $0.leftAt = LockFixture.leftAt }
            await store.receive(\.accountsLocked) { $0.unsavedLocks = [] }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { [lockedSummaryA] in $0 = [lockedSummaryA] }
            }
            await store.finish()

            #expect(ended.value == [AppFixtures.accountA])
        }

        @Test("Signing in at the lock forgets that it could not be saved")
        func signingInForgetsTheUnsavedLock() async {
            let store = makeStore(unsavedState, sessions: [policyA]) { [policyA] in
                $0.authClient.listSessionsOrThrow = { [policyA] }
            }

            await store.send(.destination(.locked(.delegate(.signedIn(AppFixtures.userA, AppFixtures.serverA))))) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.destination = AppFixtures.confirmed(AppFixtures.serverA, AppFixtures.userA)
                $0.unsavedLocks = []
            }
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("A failure that arrives after the account was opened again does not lock it")
        func lateFailureLeavesTheOpenAccount() async {
            let store = makeStore(signedInWithPolicy())

            await store.send(.lockFailed([AppFixtures.accountA, AppFixtures.accountB])) {
                $0.unsavedLocks = [AppFixtures.accountB]
            }
        }

        @Test("A launch whose lock could not be saved also locks the other accounts that require sign in")
        func launchLocksTheOtherAccounts() async {
            let other = {
                var credentials = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
                credentials.requireSignIn = RequireSignIn()
                return credentials
            }()
            let store = makeStore(AppFeature.State(), sessions: [policyA, other]) { [policyA] in
                $0.authClient.lockSessions = { _ in throw AuthClientError.network(TestSession.cookieValue) }
                $0.authClient.restoreSession = { policyA }
                $0.authClient.listSessionsOrThrow = { [policyA, other] }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            await store.receive(\.lockFailed) {
                $0.unsavedLocks = [AppFixtures.accountA, AppFixtures.accountB]
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock {
                    $0 = [AccountSummary(policyA, isActive: true), AccountSummary(other, isActive: false)]
                }
            }
            await store.send(.activateAccount(other))
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: AccountSummary(other.locked, isActive: true)))
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test(
            "A launch that can neither lock nor read the accounts asks for a sign in before opening one that requires it"
        )
        func anUnreadableLaunchLocksEveryAccountThatRequiresIt() async {
            let other = {
                var credentials = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
                credentials.requireSignIn = RequireSignIn()
                return credentials
            }()
            let store = makeStore(AppFeature.State(), sessions: [policyA, other]) { [policyA] in
                $0.authClient.lockSessions = { _ in throw AuthClientError.network(TestSession.cookieValue) }
                $0.authClient.restoreSession = { policyA }
                $0.authClient.listSessionsOrThrow = { throw AuthClientError.network(TestSession.cookieValue) }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            await store.receive(\.lockFailed) { $0.unsavedLocks = nil }
            await store.send(.activateAccount(other))
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: AccountSummary(other.locked, isActive: true)))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock {
                    $0 = [AccountSummary(policyA, isActive: true), AccountSummary(other, isActive: false)]
                }
                $0.unsavedLocks = [AppFixtures.accountA, AppFixtures.accountB]
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("A sign in after a launch that could not read the accounts locks the others that require it")
        func signInLocksTheAccountsTheLaunchMissed() async {
            let store = makeStore(AppFeature.State(destination: .unauthenticated(.init())), sessions: [policyA]) {
                [policyA] in
                $0.authClient.listSessionsOrThrow = {
                    [policyA, AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)]
                }
            }

            await store.send(.destination(.unauthenticated(.delegate(.authenticated(
                AppFixtures.userB,
                AppFixtures.serverB
            ))))) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeB }
                $0.didAuthenticateFromLogin = true
                $0.destination = AppFixtures.confirmed(AppFixtures.serverB, AppFixtures.userB)
            }
            await store.receive(\.lockFailed) { $0.unsavedLocks = [AppFixtures.accountA] }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock { $0 = [AccountSummary(policyA, isActive: true)] }
            }
            await store.finish()
        }
    }
}
