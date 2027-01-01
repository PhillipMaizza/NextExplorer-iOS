import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AccountSwitcherFeatureTests {
    typealias Change = SettingsFeature.State.AccountChange

    private let active = AccountSummary(
        id: "active",
        username: "active",
        serverURL: SettingsTestSupport.serverURL,
        isActive: true
    )
    private let other = AccountSummary(
        id: TestValue.other,
        username: TestValue.other,
        serverURL: SettingsTestSupport.serverURL,
        isActive: false
    )

    private func makeStore(
        change: Change = .idle,
        pendingRemoval: AccountSummary? = nil,
        pendingSwitch: String? = nil
    ) -> TestStoreOf<AccountSwitcherFeature> {
        let state = AccountSwitcherFeature.State(
            accountChange: change,
            accountPanel: .closed,
            accountPendingRemoval: pendingRemoval,
            accountPendingSwitch: pendingSwitch
        )
        state.$accounts.withLock { [active, other] in $0 = [active, other] }
        return TestStore(initialState: state) { AccountSwitcherFeature() }
    }

    @Test("A switch shows as running only from rest or after a failure, never over a sign out", arguments: [
        (Change.idle, Change.switching),
        (.failed, .switching),
        (.signOutFailed, .confirmingSignOut),
        (.confirmingSignOut, .confirmingSignOut),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.switching, .switching),
    ])
    func switchStarted(from: Change, to: Change) async {
        let store = makeStore(change: from)

        await store.send(.switchStarted, assert: from == to ? nil : { $0.accountChange = to })
        #expect(store.state.isBusy == [.switching, .signingOut, .leaving].contains(to))
    }

    @Test("Sign Out asks only from rest or after a failure, never over a sign out already running", arguments: [
        (Change.idle, Change.confirmingSignOut),
        (.failed, .confirmingSignOut),
        (.confirmingSignOut, .confirmingSignOut),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.signOutFailed, .signOutFailed),
    ])
    func signOutTapped(from: Change, expected: Change) async {
        let store = makeStore(change: from)

        if from == expected {
            await store.send(.signOutButtonTapped)
        } else {
            await store.send(.signOutButtonTapped) { $0.accountChange = expected }
        }
    }

    @Test("Cancel withdraws only the question and keeps a failure, never a running sign out", arguments: [
        (Change.idle, Change.idle),
        (.confirmingSignOut, .idle),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.failed, .failed),
        (.signOutFailed, .failed),
    ])
    func cancelButtonTapped(from: Change, expected: Change) async {
        let store = makeStore(change: from)

        if from == expected {
            await store.send(.cancelSignOutButtonTapped)
        } else {
            await store.send(.cancelSignOutButtonTapped) { $0.accountChange = expected }
        }
    }

    @Test("Confirm hands the sign out up only from the question or a retry, never twice", arguments: [
        (Change.idle, false),
        (.confirmingSignOut, true),
        (.signingOut, false),
        (.leaving, false),
        (.failed, false),
        (.signOutFailed, true),
    ])
    func confirmButtonTapped(from: Change, signsOut: Bool) async {
        let store = makeStore(change: from)

        await store.send(.confirmSignOutButtonTapped)
        if signsOut {
            await store.receive(\.delegate, .signOut)
        }
    }

    @Test
    func tappingTheActiveAccountSwitchesNothing() async {
        let store = makeStore()

        await store.send(.switchAccountButtonTapped("active"))
    }

    @Test
    func tappingAnotherAccountAsksTheRootToSwitch() async {
        let store = makeStore()

        await store.send(.switchAccountButtonTapped(TestValue.other))
        await store.receive(\.delegate, .switchRequested(TestValue.other))
    }

    @Test
    func discardingAndSwitchingHandsTheHeldAccountUp() async {
        let store = makeStore(pendingSwitch: TestValue.other)

        await store.send(.switchDiscardingChangesConfirmed) { $0.accountPendingSwitch = nil }
        await store.receive(\.delegate, .switchAccount(TestValue.other))
        await store.send(.switchDiscardingChangesConfirmed)
    }

    @Test
    func keepingTheEditsDropsTheHeldAccount() async {
        let store = makeStore(pendingSwitch: TestValue.other)

        await store.send(.switchDiscardingChangesCancelled) { $0.accountPendingSwitch = nil }
    }

    @Test
    func removingAnAccountAsksFirstAndHandsTheIDUp() async {
        let store = makeStore()

        await store.send(.removeAccountConfirmed)
        await store.send(.removeAccountButtonTapped(other)) { $0.accountPendingRemoval = other }
        await store.send(.removeAccountCancelled) { $0.accountPendingRemoval = nil }
        await store.send(.removeAccountButtonTapped(other)) { $0.accountPendingRemoval = other }
        await store.send(.removeAccountConfirmed) { $0.accountPendingRemoval = nil }
        await store.receive(\.delegate, .removeAccount(TestValue.other))
    }

    @Test
    func thePanelFollowsTheSidebarAndAddingAccountsIsHandedUp() async {
        let store = makeStore()
        let server = SettingsTestSupport.serverURL

        await store.send(.accountPanelChanged(.addAccount)) { $0.accountPanel = .addAccount }
        await store.send(.addAccountButtonTapped(on: nil))
        await store.receive(\.delegate, .addAccountRequested(on: nil))
        await store.send(.addAccountButtonTapped(on: server))
        await store.receive(\.delegate, .addAccountRequested(on: server))
    }

    @Test("A sign out the root started disables the screen, a failure clears only a failure", arguments: [
        (Change.idle, Change.idle),
        (.confirmingSignOut, .confirmingSignOut),
        (.signingOut, .signingOut),
        (.leaving, .leaving),
        (.failed, .idle),
        (.signOutFailed, .confirmingSignOut),
    ])
    func failureCleared(from: Change, expected: Change) async {
        let store = makeStore(change: from)

        if from == expected {
            await store.send(.failureCleared)
        } else {
            await store.send(.failureCleared) { $0.accountChange = expected }
        }
    }

    @Test("A failed sign out keeps its question up for a retry, any other failure leaves nothing open", arguments: [
        (Change.idle, Change.failed),
        (.confirmingSignOut, .failed),
        (.signingOut, .signOutFailed),
        (.leaving, .failed),
        (.failed, .failed),
        (.signOutFailed, .failed),
    ])
    func changeFailed(from: Change, expected: Change) async {
        let store = makeStore(change: from)

        if from == expected {
            await store.send(.changeFailed)
        } else {
            await store.send(.changeFailed) { $0.accountChange = expected }
        }
    }

    @Test
    func theRootStartingASignOutAndAnotherAccountTakingOverMoveThePhase() async {
        let store = makeStore(change: .confirmingSignOut)

        await store.send(.signOutStarted) { $0.accountChange = .signingOut }
        await store.send(.changeResolved) { $0.accountChange = .idle }
        await store.send(.changeResolved)
    }

    @Test(
        "The last account gone leaves a running sign out disabled while the prompt closes, and drops the removal",
        arguments: [
            (Change.idle, Change.idle),
            (.confirmingSignOut, .idle),
            (.signingOut, .leaving),
            (.leaving, .leaving),
            (.failed, .idle),
            (.signOutFailed, .idle),
        ]
    )
    func lastAccountLeft(from: Change, expected: Change) async {
        let store = makeStore(change: from, pendingRemoval: other)

        await store.send(.lastAccountLeft) {
            $0.accountChange = expected
            $0.accountPendingRemoval = nil
        }
    }

    @Test
    func theSettingsScreenHoldsAnAccountToSwitchToUntilTheEditsAreDecided() async {
        let store = makeStore()

        await store.send(.switchDiscardPrompted(TestValue.other)) { $0.accountPendingSwitch = TestValue.other }
    }

    @Test("The Accounts cell opens and closes, and Add Account shows the card and leaves the cell open")
    func accountsDisclosureAndAddAccount() async {
        let store = makeStore()

        await store.send(.accountsDisclosureToggled) { $0.disclosure = .expanded }
        await store.send(.accountsDisclosureToggled) { $0.disclosure = .collapsed }
        await store.send(.accountsDisclosureToggled) { $0.disclosure = .expanded }
        await store.send(.accountCardAddAccountTapped) { $0.card = .addAccount }
        await store.send(.accountCardClosed) { $0.card = .hidden }
    }

    @Test("Switch asks first, and confirming closes the cell and switches")
    func switchAccountConfirmed() async {
        let store = makeStore()

        await store.send(.accountsDisclosureToggled) { $0.disclosure = .expanded }
        await store.send(.switchAccountRequested(other)) { $0.accountPendingSwitchConfirmation = other }
        await store.send(.switchAccountConfirmed) {
            $0.accountPendingSwitchConfirmation = nil
            $0.disclosure = .collapsed
        }
        await store.receive(.switchAccountButtonTapped(other.id))
        await store.receive(\.delegate, .switchRequested(other.id))
    }

    @Test("An account removed while the switch prompt is open is not switched to")
    func switchAccountConfirmedAfterRemoval() async {
        let store = makeStore()

        await store.send(.accountsDisclosureToggled) { $0.disclosure = .expanded }
        await store.send(.switchAccountRequested(other)) { $0.accountPendingSwitchConfirmation = other }
        store.state.$accounts.withLock { [active] in $0 = [active] }
        await store.send(.switchAccountConfirmed) { $0.accountPendingSwitchConfirmation = nil }
    }

    @Test("Cancelling the switch prompt leaves the cell open and the account alone")
    func switchAccountCancelled() async {
        let store = makeStore()

        await store.send(.accountsDisclosureToggled) { $0.disclosure = .expanded }
        await store.send(.switchAccountRequested(other)) { $0.accountPendingSwitchConfirmation = other }
        await store.send(.switchAccountCancelled) { $0.accountPendingSwitchConfirmation = nil }
    }

    @Test("Confirming with nothing asked does nothing")
    func switchAccountConfirmedWithoutRequest() async {
        let store = makeStore()

        await store.send(.switchAccountConfirmed)
    }

    @Test("Dismissing the sheet itself hides a shown card but leaves a chosen server for the dismiss handler")
    func accountCardSheetDismissed() async {
        let store = makeStore()

        await store.send(.accountCardSheetDismissed)
        await store.send(.accountCardAddAccountTapped) { $0.card = .addAccount }
        await store.send(.accountCardSheetDismissed) { $0.card = .hidden }
        await store.send(.accountCardServerChosen(nil)) { $0.card = .chosen(nil) }
        await store.send(.accountCardSheetDismissed)
    }

    @Test("A chosen server starts the add flow once the sheet has finished dismissing", arguments: [
        nil,
        SettingsTestSupport.serverURL,
    ])
    func accountCardServerRunsAfterDismiss(serverURL: URL?) async {
        let store = makeStore()

        await store.send(.accountCardServerChosen(serverURL)) { $0.card = .chosen(serverURL) }
        await store.send(.accountCardSheetDidDismiss) { $0.card = .hidden }
        await store.receive(.addAccountButtonTapped(on: serverURL))
        await store.receive(\.delegate, .addAccountRequested(on: serverURL))
    }

    @Test("Finishing a dismiss with nothing chosen does nothing")
    func accountCardDidDismissWithoutChoice() async {
        let store = makeStore()

        await store.send(.accountCardSheetDidDismiss)
    }
}
