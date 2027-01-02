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
    @Suite("Require sign in", .isolatedDependencies)
    struct AppLockTests: AppLockSuite {
        let recorder = WipeRecorder()
        let ended = LockIsolated<[String]>([])
        let accountList = AsyncGate()

        @Test("A cold launch locks an account that requires sign in and ends its server session")
        func coldLaunchLocks() async {
            let store = makeStore(AppFeature.State()) { [policyA] in
                $0.authClient.restoreSession = { policyA.locked }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { [lockedSummaryA] in $0 = [lockedSummaryA] }
            }
            await store.finish()

            #expect(ended.value == [AppFixtures.accountA])
            #expect(recorder.events.value.isEmpty, "the account keeps its offline files")
        }

        @Test("A Mac window opened again keeps the account open instead of starting the app over")
        func reopenedWindowKeepsTheAccount() async {
            let store = makeStore(signedInWithPolicy())

            await store.send(.onAppear)
            await store.finish()

            #expect(ended.value.isEmpty)
            #expect(recorder.events.value.isEmpty)
        }

        @Test("Coming back after the lock time locks the account, stops its offline work and ends its session")
        func returnAfterTimeoutLocks() async {
            let store = makeStore(signedInWithPolicy())

            await store.send(.appLeft) {
                $0.leftAt = LockFixture.leftAt
            }
            store.dependencies.date = .constant(LockFixture.longAway)
            await store.send(.appReturned) {
                $0.leftAt = nil
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            await store.receive(\.accountsLocked)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { [lockedSummaryA] in $0 = [lockedSummaryA] }
            }
            await store.finish()

            #expect(ended.value == [AppFixtures.accountA])
            #expect(recorder.events.value == [.thumbnailMemoryCleared])
        }

        @Test("A server that does not answer never holds back another account's sign out", .timeLimit(.minutes(1)))
        func everyLockedSessionEndsAtOnce() async {
            let other = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
            let secondAsked = AsyncGate()
            await withDependencies { [ended, policyA] in
                recorder.install(into: &$0)
                $0.authClient.endSession = { credentials in
                    if credentials.accountID == policyA.accountID {
                        try? await secondAsked.wait()
                    } else {
                        secondAsked.open()
                    }
                    ended.withValue { $0.append(credentials.accountID) }
                }
            } operation: {
                let feature = AppFeature()
                await AppFeature.endLockedSessions(
                    [policyA, other],
                    authClient: feature.authClient,
                    accountCacheWipe: feature.accountCacheWipe
                )
            }

            #expect(Set(ended.value) == [AppFixtures.accountA, AppFixtures.accountB])
        }

        @Test("Leaving from the lock screen still locks another account set to lock immediately")
        func leavingTheLockScreenLocksTheOtherAccount() async {
            let other = {
                var credentials = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
                credentials.requireSignIn = RequireSignIn(lockAfter: .immediately)
                return credentials
            }()
            let state = AppFeature.State(destination: .locked(LockFeature.State(account: lockedSummaryA)))
            state.$accounts.withLock {
                $0 = [lockedSummaryA, AccountSummary(other, isActive: false)]
            }
            let locked = AccountSummary(other.locked, isActive: false)
            let store = makeStore(state, sessions: [policyA.locked, other.locked]) {
                $0.authClient.lockSessions = { shouldLock in shouldLock(other) ? [other] : [] }
            }

            await store.send(.appLeft) {
                $0.leftAt = LockFixture.leftAt
            }
            await store.receive(\.accountsLocked)
            accountList.open()
            await store.receive(\.accountsRefreshed) { [lockedSummaryA] in
                $0.$accounts.withLock { $0 = [lockedSummaryA, locked] }
            }
            await store.finish()

            #expect(ended.value == [AppFixtures.accountB])
        }

        @Test("Switching to a locked account stops the leaving account's offline work and shows the lock")
        func switchToLockedAccount() async {
            let lockedB = {
                var credentials = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
                credentials.requireSignIn = RequireSignIn()
                return credentials.locked
            }()
            let summaryB = AccountSummary(lockedB, isActive: true)
            let store = makeStore(signedInWithPolicy(), sessions: [policyA, lockedB]) {
                $0.authClient.activeAccountID = { AppFixtures.accountB }
            }

            await store.send(.activateAccount(lockedB)) {
                $0.returnAccountID = AppFixtures.accountA
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: summaryB))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock { $0 = [AccountSummary(policyA, isActive: false), summaryB] }
            }
            await store.finish()

            #expect(ended.value.isEmpty, "switching never ends a session")
        }

        @Test("Leaving an account set to lock immediately locks it on the way out and ends its session")
        func immediatelyLocksOnLeave() async {
            let immediate = {
                var credentials = policyA
                credentials.requireSignIn = RequireSignIn(lockAfter: .immediately)
                return credentials
            }()
            let state = AppFeature.State(destination: .authenticated(AuthenticatedFeature.State(
                serverURL: AppFixtures.serverA,
                user: AppFixtures.userA
            )))
            state.$accounts.withLock { $0 = [AccountSummary(immediate, isActive: true)] }
            let locked = AccountSummary(immediate.locked, isActive: true)
            let store = makeStore(state, sessions: [immediate.locked]) {
                $0.authClient.lockSessions = { shouldLock in shouldLock(immediate) ? [immediate] : [] }
            }

            await store.send(.appLeft) {
                $0.leftAt = LockFixture.leftAt
            }
            await store.receive(\.destination.authenticated.mainTab.offline.accountDeactivated, AppFixtures.accountA)
            await store.receive(\.destination.authenticated.mainTab.downloadQueue.accountLeft)
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: locked))
            }
            await store.receive(\.accountsLocked)
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [locked] }
            }
            await store.send(.appReturned) {
                $0.leftAt = nil
            }
            await store.finish()

            #expect(ended.value == [AppFixtures.accountA])
        }

        @Test("A launch whose lock could not be saved still shows the lock for an account that requires sign in")
        func launchFailsClosed() async {
            let store = makeStore(AppFeature.State()) { [policyA] in
                $0.authClient.lockSessions = { _ in throw AuthClientError.network(TestSession.cookieValue) }
                $0.authClient.restoreSession = { policyA }
                $0.authClient.listSessionsOrThrow = { [policyA] }
            }

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .locked(LockFeature.State(account: lockedSummaryA))
            }
            await store.receive(\.lockFailed) { $0.unsavedLocks = [AppFixtures.accountA] }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { [lockedSummaryA] in $0 = [lockedSummaryA] }
            }
            await store.finish()
        }

        @Test("Changing require sign in in Settings stores it on that account, then lists the accounts again")
        func settingsChangeIsStored() async {
            let saved = LockIsolated<[RequireSignIn?]>([])
            let store = makeStore(signedInWithPolicy(), sessions: [policyA]) {
                $0.authClient.setRequireSignIn = { id, policy in
                    #expect(id == AppFixtures.accountA)
                    saved.withValue { $0.append(policy) }
                }
            }
            let change = AppFeature.Action.destination(.authenticated(.mainTab(.delegate(
                .requireSignInChanged(accountID: AppFixtures.accountA, nil)
            ))))

            await store.send(change)
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(saved.value == [nil])
        }

        @Test("A require sign in change the keychain refuses shows a notice and lists the accounts again")
        func settingsChangeFailureIsShown() async {
            let store = makeStore(signedInWithPolicy(), sessions: [policyA]) {
                $0.authClient.setRequireSignIn = { _, _ in throw AuthClientError.network(TestSession.cookieValue) }
            }
            let change = AppFeature.Action.destination(.authenticated(.mainTab(.delegate(
                .requireSignInChanged(accountID: AppFixtures.accountA, nil)
            ))))

            await store.send(change)
            accountList.open()
            await store.receive(\.destination.authenticated.mainTab.saveFailed) {
                guard var authenticated = $0.destination.authenticated else { return }
                authenticated.mainTab.saveFailedNotice = L10n.Common.saveFailed
                $0.destination = .authenticated(authenticated)
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("Coming back before the lock time keeps the app open")
        func shortAbsenceKeepsOpen() async {
            let store = makeStore(signedInWithPolicy())

            await store.send(.appLeft) {
                $0.leftAt = LockFixture.leftAt
            }
            store.dependencies.date = .constant(LockFixture.shortAway)
            await store.send(.appReturned) {
                $0.leftAt = nil
            }

            #expect(ended.value.isEmpty)
        }
    }
}
