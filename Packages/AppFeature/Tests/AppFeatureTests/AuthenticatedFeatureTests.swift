@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
import Dependencies
import FilesClient
@testable import FilesFeature
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

extension AppSuites {
    @MainActor
    @Suite("AuthenticatedFeature", .isolatedDependencies)
    struct AuthenticatedFeatureTests {
        typealias Store = TestStore<AuthenticatedFeature.State, AuthenticatedFeature.Action>

        enum Constants {
            static let promptDismissDuration: Duration = .seconds(0.4)
            static let keychainFailure = "keychain unreadable"
            static let unknownAccountID = "https://unknown.example.com|nobody"
        }

        let credentialsB = AppFixtures.credentials(AppFixtures.serverB, TestUser.bob)
        private let recorder = WipeRecorder()

        func makeStore(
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
            state.mainTab.settings.account.accountChange = .confirmingSignOut
            let store = makeStore(state, clock: clock)

            await store.send(.mainTab(.delegate(.signOutButtonTapped)))
            await store.receive(\.mainTab.settings.account.signOutStarted) {
                $0.mainTab.settings.account.accountChange = .signingOut
            }
            await store.receive(\.accountChangeResolved)
            await store.receive(\.mainTab.settings.account.lastAccountLeft) {
                $0.mainTab.settings.account.accountChange = .leaving
            }
            await clock.advance(by: Constants.promptDismissDuration)
            await store.receive(\.delegate.activeAccountChanged, nil)
        }

        @Test("Removing the last account closes its removal prompt before the login screen is requested")
        func lastAccountRemovalDismissesItsPromptBeforeHandingOff() async {
            let clock = TestClock()
            var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
            state.mainTab.settings.account.accountPendingRemoval = AppFixtures.summaryA
            let store = makeStore(state, clock: clock)

            await store.send(.mainTab(.delegate(.removeAccount(AppFixtures.accountA))))
            await store.receive(\.mainTab.settings.account.failureCleared)
            await store.receive(\.accountChangeResolved)
            await store.receive(\.mainTab.settings.account.lastAccountLeft) {
                $0.mainTab.settings.account.accountPendingRemoval = nil
            }
            await clock.advance(by: Constants.promptDismissDuration)
            await store.receive(\.delegate.activeAccountChanged, nil)
        }

        // MARK: Another account remains

        @Test("Signing out with another account left hands off at once, with no wait for a prompt to close")
        func signOutFallsThroughToNextAccountAtOnce() async {
            let store = makeStore {
                $0.authClient.removeAccount = { [credentialsB] _ in credentialsB }
            }

            await store.send(.mainTab(.delegate(.signOutButtonTapped)))
            await store.receive(\.mainTab.settings.account.signOutStarted) {
                $0.mainTab.settings.account.accountChange = .signingOut
            }
            await store.receive(\.accountChangeResolved, credentialsB)
            await store.receive(\.mainTab.settings.account.changeResolved) {
                $0.mainTab.settings.account.accountChange = .idle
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
                ? { $0.mainTab.settings.account.accountChange = .signingOut }
                : nil
            let markSignedOut: ((inout AuthenticatedFeature.State) -> Void)? = trigger.isSignOut
                ? { $0.mainTab.settings.account.accountChange = .idle }
                : nil

            await store.send(trigger.action)
            if trigger.isSignOut {
                await store.receive(\.mainTab.settings.account.signOutStarted, assert: markSigningOut)
            } else {
                await store.receive(\.mainTab.settings.account.failureCleared)
            }
            await store.receive(\.accountChangeResolved, credentialsB)
            await store.receive(\.mainTab.settings.account.changeResolved, assert: markSignedOut)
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
                    .uploadThumbnailsAccountCleared(AppFixtures.accountA),
                    .offlineAccountCleared(AppFixtures.accountA),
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
                ? { $0.mainTab.settings.account.accountChange = .signingOut }
                : nil

            await store.send(trigger.action)
            if trigger.isSignOut {
                await store.receive(\.mainTab.settings.account.signOutStarted, assert: markSigningOut)
            } else {
                await store.receive(\.mainTab.settings.account.failureCleared)
            }
            await store.receive(\.accountChangeFailed)
            await store.receive(\.mainTab.settings.account.changeFailed) {
                $0.mainTab.settings.account.accountChange = trigger.isSignOut ? .signOutFailed : .failed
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
            await store.receive(\.mainTab.settings.account.switchStarted) {
                $0.mainTab.settings.account.accountChange = .switching
            }
            await store.receive(\.accountChangeFailed)
            await store.receive(\.mainTab.settings.account.changeFailed) {
                $0.mainTab.settings.account.accountChange = .failed
            }
            await store.send(.mainTab(.delegate(.switchAccount(Constants.unknownAccountID))))
            await store.receive(\.mainTab.settings.account.switchStarted) {
                $0.mainTab.settings.account.accountChange = .switching
            }
            await store.receive(\.mainTab.settings.account.failureCleared) {
                $0.mainTab.settings.account.accountChange = .idle
            }
            await store.finish()

            #expect(recorder.events.value.isEmpty)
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
            await store.receive(\.mainTab.settings.account.switchStarted) {
                $0.mainTab.settings.account.accountChange = .switching
            }
            await store.receive(\.accountChangeResolved, credentialsB)
            await store.receive(\.mainTab.settings.account.changeResolved) {
                $0.mainTab.settings.account.accountChange = .idle
            }
            await store.receive(\.delegate.activeAccountChanged, credentialsB)

            #expect(requestedID.value == TestAccountID.secondServerBob)
            #expect(recorder.events.value.isEmpty, "switching wipes nothing")
        }
    }
}
