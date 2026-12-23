@testable import AppFeature
import AuthClient
import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

extension AppSuites.AuthenticatedFeatureTests {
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
        state.mainTab.settings.account.accountChange = from
        let store = makeStore(state, clock: clock)

        await store.send(.accountChangeResolved(nil))
        if from == expected {
            await store.receive(\.mainTab.settings.account.lastAccountLeft)
        } else {
            await store
                .receive(\.mainTab.settings.account.lastAccountLeft) {
                    $0.mainTab.settings.account.accountChange = expected
                }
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
        state.mainTab.settings.account.accountChange = from
        let store = makeStore(state)
        let credentialsB = credentialsB

        await store.send(.accountChangeFailed)
        if from == failed {
            await store.receive(\.mainTab.settings.account.changeFailed)
        } else {
            await store
                .receive(\.mainTab.settings.account.changeFailed) {
                    $0.mainTab.settings.account.accountChange = failed
                }
        }
        await store.send(.accountChangeResolved(credentialsB))
        await store
            .receive(\.mainTab.settings.account.changeResolved) { $0.mainTab.settings.account.accountChange = .idle
            }
        await store.receive(\.delegate.activeAccountChanged, credentialsB)
    }

    struct AccountChangeCase: Sendable {
        let from: SettingsFeature.State.AccountChange
        let expected: SettingsFeature.State.AccountChange
        let switched: SettingsFeature.State.AccountChange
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
            AccountChangeCase(from: .idle, expected: .idle, switched: .switching, failed: .failed),
            AccountChangeCase(
                from: .confirmingSignOut,
                expected: .confirmingSignOut,
                switched: .confirmingSignOut,
                failed: .failed
            ),
            AccountChangeCase(from: .signingOut, expected: .signingOut, switched: .signingOut, failed: .signOutFailed),
            AccountChangeCase(from: .leaving, expected: .leaving, switched: .leaving, failed: .failed),
            AccountChangeCase(from: .failed, expected: .idle, switched: .switching, failed: .failed),
            AccountChangeCase(
                from: .signOutFailed,
                expected: .confirmingSignOut,
                switched: .confirmingSignOut,
                failed: .failed
            ),
        ]
    )
    func switchOrRemoveClearsOnlyAFailure(intent: AccountIntent, change: AccountChangeCase) async {
        var state = AuthenticatedFeature.State(serverURL: AppFixtures.serverA, user: AppFixtures.userA)
        state.mainTab.settings.account.accountChange = change.from
        let store = makeStore(state) {
            $0.authClient.switchAccount = { _ in throw AuthClientError.keychain(Constants.keychainFailure) }
            $0.authClient.removeAccount = { _ in throw AuthClientError.keychain(Constants.keychainFailure) }
        }

        await store.send(intent.action)
        if intent == .switchTo {
            await store.receive(
                \.mainTab.settings.account.switchStarted,
                assert: change.from == change.switched
                    ? nil
                    : {
                        $0.mainTab.settings.account.accountChange = change.switched
                    }
            )
        } else if change.from == change.expected {
            await store.receive(\.mainTab.settings.account.failureCleared)
        } else {
            await store
                .receive(\.mainTab.settings.account.failureCleared) {
                    $0.mainTab.settings.account.accountChange = change.expected
                }
        }
        await store.receive(\.accountChangeFailed)
        await store.receive(\.mainTab.settings.account.changeFailed) {
            $0.mainTab.settings.account.accountChange = change.failed
        }
    }
}
