@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AuthenticatedFeature", .isolatedDependencies)
    struct AuthenticatedFeatureTests {
        private typealias Store = TestStore<AuthenticatedFeature.State, AuthenticatedFeature.Action>

        private enum Constants {
            static let promptDismissDuration: Duration = .seconds(0.4)
            static let keychainFailure = "keychain unreadable"
            static let unknownAccountID = "https://unknown.example.com|nobody"
        }

        private let credentialsB = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
        private let recorder = WipeRecorder()

        private func makeStore(
            _ state: AuthenticatedFeature.State = AuthenticatedFeature.State(
                serverURL: AppFixtures.serverA,
                user: AppFixtures.userA
            ),
            clock: TestClock<Duration> = TestClock(),
            configure: (inout DependencyValues) -> Void = { _ in }
        ) -> Store {
            TestStore(initialState: state) {
                AuthenticatedFeature()
            } withDependencies: {
                recorder.install(into: &$0)
                $0.continuousClock = clock
                configure(&$0)
            }
        }

        // MARK: Last account

        @Test("The sign out confirmation closes first, and the login screen is only requested once it has slid away")
        func lastAccountSignOutDismissesThePromptBeforeHandingOff() async {
            let clock = TestClock()
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.accountChange = .confirmingSignOut
            let store = makeStore(state, clock: clock)

            await store.send(.mainTab(.delegate(.signOutButtonTapped))) {
                $0.mainTab.settings.accountChange = .signingOut
            }
            await store.receive(\.accountChangeResolved) {
                $0.mainTab.settings.accountChange = .leaving
            }
            await clock.advance(by: Constants.promptDismissDuration)
            await store.receive(\.delegate.activeAccountChanged, nil)
        }

        @Test("Removing the last account closes its removal prompt before the login screen is requested")
        func lastAccountRemovalDismissesItsPromptBeforeHandingOff() async {
            let clock = TestClock()
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.accountPendingRemoval = AppFixtures.summaryA
            let store = makeStore(state, clock: clock)

            await store.send(.mainTab(.delegate(.removeAccount(AppFixtures.accountA))))
            await store.receive(\.accountChangeResolved) {
                $0.mainTab.settings.accountPendingRemoval = nil
            }
            await clock.advance(by: Constants.promptDismissDuration)
            await store.receive(\.delegate.activeAccountChanged, nil)
        }

        @Test(
            "The last account gone leaves a running sign out disabled while its prompt closes, and any other state at rest",
            arguments: [
                (SettingsFeature.State.AccountChange.idle, SettingsFeature.State.AccountChange.idle),
                (.confirmingSignOut, .idle),
                (.signingOut, .leaving),
                (.leaving, .leaving),
                (.failed, .idle),
                (.signOutFailed, .idle),
            ]
        )
        func lastAccountGoneFromEachState(
            from: SettingsFeature.State.AccountChange,
            expected: SettingsFeature.State.AccountChange
        ) async {
            let clock = TestClock()
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.accountChange = from
            let store = makeStore(state, clock: clock)

            if from == expected {
                await store.send(.accountChangeResolved(nil))
            } else {
                await store.send(.accountChangeResolved(nil)) { $0.mainTab.settings.accountChange = expected }
            }
            await clock.advance(by: Constants.promptDismissDuration)
            await store.receive(\.delegate.activeAccountChanged, nil)
        }

        @Test(
            "A failure keeps a failed sign out's question up, and another account taking over lands every state at rest",
            arguments: [
                (SettingsFeature.State.AccountChange.idle, SettingsFeature.State.AccountChange.failed),
                (.confirmingSignOut, .failed),
                (.signingOut, .signOutFailed),
                (.leaving, .failed),
                (.failed, .failed),
                (.signOutFailed, .failed),
            ]
        )
        func handOffAndFailureFromEachState(
            from: SettingsFeature.State.AccountChange,
            failed: SettingsFeature.State.AccountChange
        ) async {
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.accountChange = from
            let store = makeStore(state)
            let credentialsB = credentialsB

            if from == failed {
                await store.send(.accountChangeFailed)
            } else {
                await store.send(.accountChangeFailed) { $0.mainTab.settings.accountChange = failed }
            }
            await store.send(.accountChangeResolved(credentialsB)) { $0.mainTab.settings.accountChange = .idle }
            await store.receive(\.delegate.activeAccountChanged, credentialsB)
        }

        // MARK: Another account remains

        @Test("Signing out with another account left hands off at once, with no wait for a prompt to close")
        func signOutFallsThroughToNextAccountAtOnce() async {
            let store = makeStore {
                $0.authClient.removeAccount = { [credentialsB] _ in credentialsB }
            }

            await store.send(.mainTab(.delegate(.signOutButtonTapped))) {
                $0.mainTab.settings.accountChange = .signingOut
            }
            await store.receive(\.accountChangeResolved, credentialsB) {
                $0.mainTab.settings.accountChange = .idle
            }
            await store.receive(\.delegate.activeAccountChanged, credentialsB)
        }

        struct DropTrigger: Sendable {
            let action: AuthenticatedFeature.Action
            let isSignOut: Bool
        }

        nonisolated static let dropTriggers = [
            DropTrigger(action: .mainTab(.delegate(.signOutButtonTapped)), isSignOut: true),
            DropTrigger(action: .mainTab(.delegate(.removeAccount(AppFixtures.accountA))), isSignOut: false),
        ]

        func seedAccountCaches(directory: DirectoryCacheStore, json: JSONCacheStore) {
            let browse = BrowseResult(
                items: [],
                access: FileAccess(
                    canRead: true,
                    canWrite: false,
                    canUpload: false,
                    canDelete: false,
                    canShare: false,
                    canDownload: true
                ),
                path: ""
            )
            for id in [AppFixtures.accountA, AppFixtures.accountB] {
                directory.bound(to: id).write(
                    serverURL: AppFixtures.serverA,
                    path: "",
                    result: browse,
                    etag: nil,
                    fetchedAt: MockDate.date
                )
                json.bound(to: id).write(key: TestCacheKey.favorites, data: Data(id.utf8))
            }
        }

        @Test(
            "Dropping the active account clears only that account's caches and keeps the next one's",
            arguments: dropTriggers
        )
        func droppingTheActiveAccountClearsOnlyItsCaches(_ trigger: DropTrigger) async {
            let directory = DirectoryCacheStore.inMemory()
            let json = JSONCacheStore.inMemory()
            seedAccountCaches(directory: directory, json: json)
            let store = makeStore {
                $0.authClient.removeAccount = { [recorder, credentialsB] id in
                    recorder.record(.accountRemoved(id))
                    return credentialsB
                }
                $0.directoryCacheStore = directory
                $0.jsonCacheStore = json
            }
            let markSigningOut: ((inout AuthenticatedFeature.State) -> Void)? = trigger.isSignOut
                ? { $0.mainTab.settings.accountChange = .signingOut }
                : nil
            let markSignedOut: ((inout AuthenticatedFeature.State) -> Void)? = trigger.isSignOut
                ? { $0.mainTab.settings.accountChange = .idle }
                : nil

            await store.send(trigger.action, assert: markSigningOut)
            await store.receive(\.accountChangeResolved, credentialsB, assert: markSignedOut)
            await store.receive(\.delegate.activeAccountChanged, credentialsB)

            #expect(directory.bound(to: AppFixtures.accountA).read(serverURL: AppFixtures.serverA, path: "") == nil)
            #expect(directory.bound(to: AppFixtures.accountB).read(serverURL: AppFixtures.serverA, path: "") != nil)
            #expect(json.bound(to: AppFixtures.accountA).read(key: TestCacheKey.favorites) == nil)
            #expect(json.bound(to: AppFixtures.accountB).read(key: TestCacheKey.favorites) != nil)
            #expect(
                recorder.events.value == [
                    .accountRemoved(AppFixtures.accountA),
                    .thumbnailMemoryCleared,
                    .previewAccountCleared(AppFixtures.accountA),
                    .offlineAccountCleared(AppFixtures.accountA),
                    .uploadThumbnailsAccountCleared(AppFixtures.accountA),
                ],
                "the account is removed from the keychain before its caches go, and the next account's stay"
            )
        }

        // MARK: Unreadable keychain

        @Test(
            "Signing out or removing with an unreadable keychain removes and wipes nothing, stops the spinner and says why",
            arguments: dropTriggers
        )
        func unreadableKeychainRemovesNothing(_ trigger: DropTrigger) async {
            let pending = PendingAccountWipes.inMemory()
            let store = makeStore {
                $0.pendingAccountWipes = pending
                $0.authClient.removeAccount = { _ in throw AuthClientError.keychain(Constants.keychainFailure) }
            }
            let markSigningOut: ((inout AuthenticatedFeature.State) -> Void)? = trigger.isSignOut
                ? { $0.mainTab.settings.accountChange = .signingOut }
                : nil

            await store.send(trigger.action, assert: markSigningOut)
            await store.receive(\.accountChangeFailed) {
                $0.mainTab.settings.accountChange = trigger.isSignOut ? .signOutFailed : .failed
            }

            #expect(pending.accounts().isEmpty)
            #expect(recorder.events.value.isEmpty, "nothing is wiped for an account that is still signed in")
        }

        @Test(
            "A switch that can't read the accounts says why, one to an unknown account does nothing, and neither reads as the last account gone"
        )
        func failedSwitchChangesNothing() async {
            let store = makeStore {
                $0.authClient.switchAccount = { id in
                    guard id == Constants.unknownAccountID else {
                        throw AuthClientError.keychain(Constants.keychainFailure)
                    }
                    return nil
                }
            }

            await store.send(.mainTab(.delegate(.switchAccount(AppFixtures.accountB))))
            await store.receive(\.accountChangeFailed) {
                $0.mainTab.settings.accountChange = .failed
            }
            await store.send(.mainTab(.delegate(.switchAccount(Constants.unknownAccountID)))) {
                $0.mainTab.settings.accountChange = .idle
            }
            await store.finish()

            #expect(recorder.events.value.isEmpty)
        }

        struct AccountChangeCase: Sendable {
            let from: SettingsFeature.State.AccountChange
            let expected: SettingsFeature.State.AccountChange
            let failed: SettingsFeature.State.AccountChange
        }

        enum AccountIntent: Sendable, CaseIterable {
            case switchTo
            case remove

            var action: AuthenticatedFeature.Action {
                switch self {
                case .switchTo: .mainTab(.delegate(.switchAccount(AppFixtures.accountB)))
                case .remove: .mainTab(.delegate(.removeAccount(AppFixtures.accountB)))
                }
            }
        }

        @Test(
            "Switching or removing an account clears only an earlier failure, never a sign out under way",
            arguments: AccountIntent.allCases,
            [
                AccountChangeCase(from: .idle, expected: .idle, failed: .failed),
                AccountChangeCase(from: .confirmingSignOut, expected: .confirmingSignOut, failed: .failed),
                AccountChangeCase(from: .signingOut, expected: .signingOut, failed: .signOutFailed),
                AccountChangeCase(from: .leaving, expected: .leaving, failed: .failed),
                AccountChangeCase(from: .failed, expected: .idle, failed: .failed),
                AccountChangeCase(from: .signOutFailed, expected: .confirmingSignOut, failed: .failed),
            ]
        )
        func switchOrRemoveClearsOnlyAFailure(intent: AccountIntent, change: AccountChangeCase) async {
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.accountChange = change.from
            let store = makeStore(state) {
                $0.authClient.switchAccount = { _ in throw AuthClientError.keychain(Constants.keychainFailure) }
                $0.authClient.removeAccount = { _ in throw AuthClientError.keychain(Constants.keychainFailure) }
            }

            if change.from == change.expected {
                await store.send(intent.action)
            } else {
                await store.send(intent.action) { $0.mainTab.settings.accountChange = change.expected }
            }
            await store.receive(\.accountChangeFailed) {
                $0.mainTab.settings.accountChange = change.failed
            }
        }

        // MARK: Switching and adding

        @Test("Switching account performs the switch and delegates the new active account")
        func switchAccount() async {
            let requestedID = LockIsolated<String?>(nil)
            let store = makeStore {
                $0.authClient.switchAccount = { [credentialsB] id in
                    requestedID.setValue(id)
                    return credentialsB
                }
            }

            await store.send(.mainTab(.delegate(.switchAccount(AppFixtures.accountB))))
            await store.receive(\.accountChangeResolved, credentialsB)
            await store.receive(\.delegate.activeAccountChanged, credentialsB)

            #expect(requestedID.value == TestAccountID.secondServerBob)
            #expect(recorder.events.value.isEmpty, "switching wipes nothing")
        }

        @Test("An add account request bubbles straight up to the parent")
        func addAccountRequestBubbles() async {
            let store = makeStore()

            await store.send(.mainTab(.delegate(.addAccountRequested(on: TestHost.serverURL))))
            await store.receive(\.delegate.addAccountRequested, TestHost.serverURL)
        }
    }
}
