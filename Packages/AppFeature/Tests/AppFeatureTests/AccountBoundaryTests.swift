@testable import AppFeature
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

extension AppSuites {
    /// Account boundaries: a stale signal about an account that was already left must never act on the
    /// account that is active now, and the record that lets a killed wipe finish is written before the
    /// session goes.
    @MainActor
    @Suite("Account boundary", .isolatedDependencies)
    struct AccountBoundaryTests: AccountBoundarySuite {
        private typealias AuthenticatedStore = TestStore<AuthenticatedFeature.State, AuthenticatedFeature.Action>

        private enum Fixture {
            static let keychainFailure = "keychain unreadable"
        }

        let recorder = WipeRecorder()

        private func makeAuthenticatedStore(
            _ serverURL: URL,
            _ user: User,
            clock: TestClock<Duration>,
            configure: (inout DependencyValues) -> Void = { _ in }
        ) -> AuthenticatedStore {
            TestStore(initialState: AuthenticatedFeature.State(serverURL: serverURL, user: user)) {
                AuthenticatedFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                recorder.installPendingLog(into: &$0)
                $0.continuousClock = clock
                configure(&$0)
            }
        }

        // MARK: Stale signals

        @Test("A 401 burst from an account that was already left does not tear down the active account")
        func staleExpiryAfterASwitchLeavesTheNewAccountAlone() async {
            let pending = PendingAccountWipes.inMemory()
            let store = makeStore(activeState(AppFixtures.serverB, AppFixtures.userB)) {
                $0.pendingAccountWipes = pending
                $0.authClient.me = { _ in AppFixtures.userB }
                $0.authClient.removeAccount = { _ in
                    Issue.record("the active account must not be signed out for another account's 401")
                    return nil
                }
            }
            store.state.$sessionDidExpire.withLock { $0 = true }

            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }
            await store.finish()

            #expect(pending.accounts().isEmpty)
            #expect(recorder.events.value.isEmpty, "nothing is wiped for a 401 the server does not confirm")
            #expect(store.state.currentAccountID == AppFixtures.accountB)
        }

        @Test("A network error while confirming an expiry leaves the session in place")
        func unconfirmedExpiryIsIgnored() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.me = { _ in throw AuthClientError.network(TestFailure.offline) }
                $0.authClient.removeAccount = { _ in
                    Issue.record("an unreachable server does not prove the session is gone")
                    return nil
                }
            }
            store.state.$sessionDidExpire.withLock { $0 = true }

            await store.send(.sessionExpiryDetected) {
                $0.$sessionDidExpire.withLock { $0 = false }
            }
            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        @Test(
            "An expiry confirmed while the stored accounts can't be read signs nobody out, keeps its files and says so"
        )
        func expiryWithUnreadableKeychainKeepsAccountsAndFiles() async {
            let pending = PendingAccountWipes.inMemory()
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                $0.pendingAccountWipes = pending
                $0.authClient.removeAccount = { _ in
                    throw AuthClientError.keychain(Fixture.keychainFailure)
                }
            }

            await store.send(.sessionExpiryConfirmed(accountID: AppFixtures.accountA))
            await store.receive(\.destination.authenticated.mainTab.saveFailed) {
                guard var authenticated = $0.destination.authenticated else { return }
                authenticated.mainTab.saveFailedNotice = L10n.Common.saveFailed
                $0.destination = .authenticated(authenticated)
            }
            await store.finish()

            #expect(pending.accounts().isEmpty)
            #expect(recorder.events.value.isEmpty)
            #expect(store.state.currentAccountID == AppFixtures.accountA)
        }

        @Test("An expiry confirmed for an account that is no longer active is dropped")
        func staleConfirmationIsDropped() async {
            let store = makeStore(activeState(AppFixtures.serverB, AppFixtures.userB)) {
                $0.authClient.removeAccount = { _ in
                    Issue.record("the active account must not be signed out")
                    return nil
                }
            }

            await store.send(.sessionExpiryConfirmed(accountID: AppFixtures.accountA))
            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        @Test("A session check answered for an account that was left changes nothing, success or failure")
        func staleValidationResponsesAreDropped() async {
            let store = makeStore(activeState(AppFixtures.serverB, AppFixtures.userB)) {
                $0.authClient.removeAccount = { _ in
                    Issue.record("a stale failure must not sign the active account out")
                    return nil
                }
            }

            await store.send(.sessionValidationResponse(.failure(.sessionExpired), credentialsA))
            await store.send(.sessionValidationResponse(.success(AppFixtures.userA), credentialsA))
            await store.finish()

            #expect(store.state.currentAccountID == AppFixtures.accountB)
            #expect(store.state.downloadScope.isEmpty)
            #expect(recorder.events.value.isEmpty)
        }

        // MARK: Record before the session goes

        @Test("An expired session is listed as pending before its session is cleared, then wiped")
        func expiryRecordsThePendingWipeFirst() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                recorder.installPendingLog(into: &$0)
                $0.authClient.me = { _ in throw AuthClientError.sessionExpired }
            }

            await store.send(.sessionExpiryDetected)
            await store.receive(\.sessionExpiryConfirmed)
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA), .accountRemoved(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA) + WipeRecorder.fullTeardown
            )
        }

        @Test("A rejected restored session is listed as pending before its session is cleared, then wiped")
        func rejectedValidationRecordsThePendingWipeFirst() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                recorder.installPendingLog(into: &$0)
            }

            await store.send(.sessionValidationResponse(.failure(.sessionExpired), credentialsA))
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA), .accountRemoved(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA) + WipeRecorder.fullTeardown
            )
        }

        @Test("A session check answered by another user ends the session instead of showing that user")
        func validationAnsweredByAnotherUserEndsTheSession() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                recorder.installPendingLog(into: &$0)
            }

            await store.send(.sessionValidationResponse(.success(AppFixtures.userB), credentialsA))
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)

            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA), .accountRemoved(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA) + WipeRecorder.fullTeardown
            )
        }

        @Test("Another person behind the same username ends the session")
        func validationAnsweredByANamesakeEndsTheSession() async {
            let namesake = User(id: AppFixtures.userB.id, username: AppFixtures.userA.username, email: nil)
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                recorder.installPendingLog(into: &$0)
            }

            await store.send(.sessionValidationResponse(.success(namesake), credentialsA))
            await store.receive(\.activeAccountTornDown) {
                $0.destination = .unauthenticated(.init())
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()
        }

        @Test("A person renamed on the server keeps the account and its files")
        func validationAnsweredUnderANewNameKeepsTheAccount() async {
            let renamed = User(id: AppFixtures.userA.id, username: TestUser.bob, email: nil)
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                recorder.installPendingLog(into: &$0)
            }

            await store.send(.sessionValidationResponse(.success(renamed), credentialsA)) {
                $0.$downloadScope.withLock { $0 = AppFixtures.downloadScopeA }
            }
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(recorder.events.value == [])
        }

        @Test("Signing out lists the account as pending before removing its session, then wipes it")
        func signOutRecordsThePendingWipeFirst() async {
            let clock = TestClock()
            let store = makeAuthenticatedStore(AppFixtures.serverA, AppFixtures.userA, clock: clock)

            await store.send(.mainTab(.delegate(.signOutButtonTapped)))
            await store.receive(\.mainTab.settings.account.signOutStarted) {
                $0.mainTab.settings.account.accountChange = .signingOut
            }
            await store.receive(\.accountChangeResolved, nil)
            await store.receive(\.mainTab.settings.account.lastAccountLeft) {
                $0.mainTab.settings.account.accountChange = .leaving
            }
            await clock.advance(by: .seconds(0.4))
            await store.receive(\.delegate.activeAccountChanged, nil)

            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountA), .accountRemoved(AppFixtures.accountA)]
                    + WipeRecorder.accountWipe(AppFixtures.accountA)
            )
        }

        @Test("Removing an account lists it as pending before removing its session, then wipes it")
        func removeAccountRecordsThePendingWipeFirst() async {
            let clock = TestClock()
            let store = makeAuthenticatedStore(AppFixtures.serverA, AppFixtures.userA, clock: clock)

            await store.send(.mainTab(.delegate(.removeAccount(AppFixtures.accountB))))
            await store.receive(\.mainTab.settings.account.failureCleared)
            await store.receive(\.accountChangeResolved, nil)
            await store.receive(\.mainTab.settings.account.lastAccountLeft)
            await clock.advance(by: .seconds(0.4))
            await store.receive(\.delegate.activeAccountChanged, nil)

            await store.finish()

            #expect(
                recorder.events.value == [.pendingAdded(AppFixtures.accountB), .accountRemoved(AppFixtures.accountB)]
                    + WipeRecorder.accountWipe(AppFixtures.accountB)
            )
        }

        // MARK: Certificates

        @Test("An unreadable keychain never prunes certificates, share uploads or upload defaults")
        func unreadableKeychainDoesNotPrune() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.listSessionsOrThrow = { throw AuthClientError.keychain(Fixture.keychainFailure) }
            }

            await store.send(.destination(.authenticated(.delegate(.activeAccountChanged(credentialsA)))))
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(
                recorder.events.value.isEmpty,
                "pruned \(recorder.events.value) on a keychain that could not be read"
            )
        }

        @Test("A readable keychain still prunes to the servers and accounts that remain")
        func readableKeychainPrunes() async {
            let store = makeStore(activeState(AppFixtures.serverA, AppFixtures.userA)) {
                $0.authClient.listSessionsOrThrow = { [credentialsA] in [credentialsA] }
            }

            await store.send(.destination(.authenticated(.delegate(.activeAccountChanged(credentialsA)))))
            await store.receive(\.accountsRefreshed)
            await store.finish()

            #expect(recorder.events.value == WipeRecorder.prune(
                origins: [AppFixtures.originA],
                accounts: [AppFixtures.accountA]
            ))
        }
    }
}
