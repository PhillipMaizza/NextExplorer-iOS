@testable import AppFeature
import AppStorageKeys
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("Require sign in at the lock", .isolatedDependencies)
    struct AppUnlockTests: AppLockSuite {
        let recorder = WipeRecorder()
        let ended = LockIsolated<[String]>([])
        let accountList = AsyncGate()

        @Test("Locking with offline files off wipes that account's caches and offline files")
        func lockWithoutOfflineFilesWipes() async {
            let policy = {
                var credentials = policyA
                credentials.requireSignIn?.shouldKeepOfflineFiles = false
                return credentials
            }()
            let store = makeStore(AppFeature.State(), sessions: [policy.locked]) {
                $0.authClient.lockSessions = { _ in [policy] }
                $0.authClient.restoreSession = { policy.locked }
            }
            let locked = AccountSummary(policy.locked, isActive: true)

            await store.send(.onAppear)
            await store.receive(\.sessionRestoreResponse) {
                $0.destination = .locked(LockFeature.State(account: locked))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [locked] }
            }
            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA)
                    + [.pendingRemoved(AppFixtures.accountA)]
            )
        }

        @Test(
            "Signing in again as the locked account opens it without any wipe, from the inline form through its accent flood",
            arguments: [false, true]
        )
        func unlockSameAccountKeepsData(isInline: Bool) async {
            var state = lockedState()
            if isInline, case var .locked(lock) = state.destination {
                lock.signIn = LoginFormFeature.State(host: TestHost.firstServer)
                state.destination = .locked(lock)
            }
            let store = makeStore(state, sessions: [policyA]) { [policyA] in
                $0.authClient.listSessionsOrThrow = { [policyA] }
            }

            await store.send(.destination(.locked(.delegate(.signedIn(AppFixtures.userA, AppFixtures.serverA))))) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
                $0.didAuthenticateFromLogin = isInline
                $0.destination = .authenticated(AuthenticatedFeature.State(
                    serverURL: AppFixtures.serverA,
                    user: AppFixtures.userA
                ))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock { $0 = [AccountSummary(policyA, isActive: true)] }
            }
            await store.finish()

            #expect(recorder.events.value == [.pendingRemoved(AppFixtures.accountA)])
        }

        @Test("Signing in as another account at the lock is refused and the locked account stays active")
        func otherAccountRefused() async {
            let switched = LockIsolated<[String]>([])
            let store = makeStore(lockedState()) { [policyA] in
                $0.authClient.switchAccount = { id in
                    switched.withValue { $0.append(id) }
                    return policyA.locked
                }
            }

            await store.send(.destination(.locked(.delegate(.signedIn(AppFixtures.userB, AppFixtures.serverB)))))
            await store.receive(\.destination.locked.otherAccountRefused) {
                $0.destination.modify(\.locked) { $0.problem = .otherAccount }
            }
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(recorder.events.value == [.accountRemoved(AppFixtures.accountB)])
            #expect(switched.value == [AppFixtures.accountA])
        }

        @Test("Picking an account that no longer exists on the lock says so")
        func lockSwitchToMissingAccountIsReported() async {
            let store = makeStore(lockedState(), sessions: [policyA.locked]) {
                $0.authClient.switchAccount = { _ in nil }
            }

            await store.send(.destination(.locked(.delegate(.switchAccount(AppFixtures.accountB)))))
            await store.receive(\.destination.locked.switchFailed) {
                guard var locked = $0.destination.locked else { return }
                locked.problem = .switchFailed
                $0.destination = .locked(locked)
            }
        }

        @Test("The accounts list is read again only after every session is cleared")
        func accountListIsReadAfterTheWipe() async {
            let store = makeStore(lockedState(), sessions: []) { [recorder, accountList] in
                $0.authClient.listSessions = {
                    try? await accountList.wait()
                    recorder.record(.sessionsListed)
                    return []
                }
            }

            await store.send(.destination(.locked(.delegate(.signOutRequested))))
            await store.receive(\.lockedAccountSignedOut) {
                $0.destination = .unauthenticated(.init())
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [] }
            }
            await store.finish()

            let events = recorder.events.value
            let cleared = events.firstIndex(of: .sessionsCleared)
            let listed = events.lastIndex(of: .sessionsListed)
            #expect(cleared != nil && listed != nil && cleared! < listed!)
        }

        @Test("A locked account that cannot be made active again after a refused sign in says so")
        func otherAccountRefusedWithoutRestore() async {
            let store = makeStore(lockedState()) {
                $0.authClient.switchAccount = { _ in throw AuthClientError.network(TestSession.cookieValue) }
            }

            await store.send(.destination(.locked(.delegate(.signedIn(AppFixtures.userB, AppFixtures.serverB)))))
            await store.receive(\.destination.locked.otherAccountRefused) {
                $0.destination.modify(\.locked) { $0.problem = .otherAccount }
            }
            await store.receive(\.destination.locked.switchFailed) {
                $0.destination.modify(\.locked) { $0.problem = .switchFailed }
            }
            accountList.open()
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("Signing the last locked account out wipes it and returns to the login screen")
        func signOutFromLock() async {
            let defaults = InMemoryDefaults()
            defaults.set(true, forKey: AppStorageKeys.preferOfflineMedia)
            let store = makeStore(lockedState(), sessions: []) { $0.defaultAppStorage = defaults }

            await store.send(.destination(.locked(.delegate(.signOutRequested))))
            await store.receive(\.lockedAccountSignedOut) {
                $0.destination = .unauthenticated(.init())
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) {
                $0.$accounts.withLock { $0 = [] }
            }
            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA), .accountRemoved(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA)
                    + WipeRecorder.fullTeardown
                    + WipeRecorder.lastSignOutCredentialWipe
            )
            #expect(recorder.scopeCalls.value == [.markWiped(AppFixtures.accountA), .set(""), .markEveryAccountWiped])
            #expect(defaults.object(forKey: AppStorageKeys.preferOfflineMedia) == nil)
        }

        @Test("A late 401 while locked never tears anything down")
        func expiryWhileLockedIsIgnored() async {
            let store = makeStore(lockedState())

            store.state.$sessionDidExpire.withLock { $0 = true }
            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }

            #expect(recorder.events.value.isEmpty)
        }

        @Test("Change beside the locked server opens Add Account and leaves the account locked")
        func lockChangeServerAddsAccount() async {
            let store = makeStore(lockedState())

            await store.send(.destination(.locked(.delegate(.addAccountRequested(on: nil))))) {
                $0.addAccount = LoginFormFeature.State()
                $0.addAccount?.savedServers = [lockedSummaryA.serverURL]
            }

            #expect(recorder.events.value.isEmpty)
            #expect(ended.value.isEmpty, "adding an account never ends the locked session")
        }

        @Test("Picking another locked account on the lock switches to it and shows its own lock")
        func lockPicksLockedAccount() async {
            let lockedB = {
                var credentials = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
                credentials.requireSignIn = RequireSignIn()
                return credentials.locked
            }()
            let summaryB = AccountSummary(lockedB, isActive: true)
            let switched = LockIsolated<[String]>([])
            let store = makeStore(lockedState(), sessions: [policyA.locked, lockedB]) {
                $0.authClient.activeAccountID = { AppFixtures.accountB }
                $0.authClient.switchAccount = { accountID in
                    switched.withValue { $0.append(accountID) }
                    return lockedB
                }
            }

            await store.send(.destination(.locked(.delegate(.switchAccount(AppFixtures.accountB)))))
            await store.receive(\.activateAccount, lockedB)
            await store.receive(\.lockShown) {
                $0.destination = .locked(LockFeature.State(account: summaryB))
            }
            accountList.open()
            await store.receive(\.accountsRefreshed) { [policyA] in
                $0.$accounts.withLock { $0 = [AccountSummary(policyA.locked, isActive: false), summaryB] }
            }
            await store.finish()

            #expect(switched.value == [AppFixtures.accountB])
            #expect(ended.value.isEmpty, "switching never ends a session")
        }

        @Test("A switch the keychain refuses on the lock is reported there and nothing else changes")
        func lockSwitchFailureIsReported() async {
            let store = makeStore(lockedState(), sessions: [policyA.locked]) {
                $0.authClient.switchAccount = { _ in throw AuthClientError.network(TestSession.cookieValue) }
            }

            await store.send(.destination(.locked(.delegate(.switchAccount(AppFixtures.accountB)))))
            await store.receive(\.destination.locked.switchFailed) {
                guard var locked = $0.destination.locked else { return }
                locked.problem = .switchFailed
                $0.destination = .locked(locked)
            }
        }
    }
}
