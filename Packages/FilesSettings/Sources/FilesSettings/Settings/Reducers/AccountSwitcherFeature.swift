import ComposableArchitecture
import CoreModels
import Foundation
import Localization

@Reducer
public struct AccountSwitcherFeature {
    @ObservableState
    public struct State: Equatable {
        var accountChange = SettingsFeature.State.AccountChange.idle
        public var accountPanel = SettingsFeature.State.AccountPanel.closed
        var accountPendingRemoval: AccountSummary?
        var accountPendingSwitch: String?
        var accountPendingSwitchConfirmation: AccountSummary?
        var card = AccountCardPhase.hidden
        var disclosure = AccountsDisclosure.collapsed
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []

        var isSigningOut: Bool {
            accountChange == .signingOut || accountChange == .leaving
        }

        var isSwitching: Bool {
            accountChange == .switching
        }

        var isBusy: Bool {
            isSigningOut || isSwitching
        }

        var isConfirmingSignOut: Bool {
            [.confirmingSignOut, .signingOut, .signOutFailed].contains(accountChange)
        }

        public var accountChangeError: String? {
            switch accountChange {
            case .failed: L10n.Settings.accountChangeFailed
            case .signOutFailed: L10n.Settings.signOutFailed
            case .idle, .confirmingSignOut, .signingOut, .leaving, .switching: nil
            }
        }
    }

    public enum Action: Equatable, Sendable {
        case accountPanelChanged(SettingsFeature.State.AccountPanel)
        case signOutButtonTapped
        case cancelSignOutButtonTapped
        case confirmSignOutButtonTapped
        case switchAccountButtonTapped(String)
        case switchDiscardingChangesConfirmed
        case switchDiscardingChangesCancelled
        case addAccountButtonTapped(on: URL?)
        case removeAccountButtonTapped(AccountSummary)
        case removeAccountCancelled
        case removeAccountConfirmed
        case signOutStarted
        case switchStarted
        case changeFailed
        case failureCleared
        case changeResolved
        case lastAccountLeft
        case switchDiscardPrompted(String)
        case accountsDisclosureToggled
        case switchAccountRequested(AccountSummary)
        case switchAccountConfirmed
        case switchAccountCancelled
        case accountCardClosed
        case accountCardAddAccountTapped
        case accountCardServerChosen(URL?)
        case accountCardSheetDismissed
        case accountCardSheetDidDismiss
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signOut
            case switchRequested(String)
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
        }
    }

    public var body: some ReducerOf<Self> {
        Reduce(reduceSignOut)
    }

    func reduceSignOut(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .accountPanelChanged(panel):
            state.accountPanel = panel
            return .none

        case .signOutButtonTapped:
            guard state.accountChange == .idle || state.accountChange == .failed else { return .none }
            state.accountChange = .confirmingSignOut
            return .none

        case .cancelSignOutButtonTapped:
            switch state.accountChange {
            case .confirmingSignOut: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .failed
            case .idle, .signingOut, .leaving, .switching, .failed: break
            }
            return .none

        case .confirmSignOutButtonTapped:
            guard state.accountChange == .confirmingSignOut || state.accountChange == .signOutFailed else {
                return .none
            }
            return .send(.delegate(.signOut))

        default:
            return reduceSwitchAndRemove(&state, action)
        }
    }

    func reduceSwitchAndRemove(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .switchAccountButtonTapped(id):
            guard state.accounts.first(where: { $0.id == id })?.isActive != true else { return .none }
            return .send(.delegate(.switchRequested(id)))

        case .switchDiscardingChangesConfirmed:
            guard let id = state.accountPendingSwitch else { return .none }
            state.accountPendingSwitch = nil
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesCancelled:
            state.accountPendingSwitch = nil
            return .none

        case let .addAccountButtonTapped(serverURL):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .removeAccountButtonTapped(account):
            state.accountPendingRemoval = account
            return .none

        case .removeAccountCancelled:
            state.accountPendingRemoval = nil
            return .none

        case .removeAccountConfirmed:
            guard let id = state.accountPendingRemoval?.id else { return .none }
            state.accountPendingRemoval = nil
            return .send(.delegate(.removeAccount(id)))

        default:
            return reduceAccountChange(&state, action)
        }
    }

    func reduceAccountChange(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .signOutStarted:
            state.accountChange = .signingOut
            return .none

        case .switchStarted:
            switch state.accountChange {
            case .idle, .failed: state.accountChange = .switching
            case .signOutFailed: state.accountChange = .confirmingSignOut
            case .confirmingSignOut, .signingOut, .leaving, .switching: break
            }
            return .none

        case .changeFailed:
            state.accountChange = state.accountChange == .signingOut ? .signOutFailed : .failed
            return .none

        case .failureCleared:
            state.accountChange = state.accountChange.afterClearingFailure
            return .none

        case .changeResolved:
            state.accountChange = .idle
            return .none

        case .lastAccountLeft:
            state.accountChange = state.isSigningOut ? .leaving : .idle
            state.accountPendingRemoval = nil
            return .none

        case let .switchDiscardPrompted(id):
            state.accountPendingSwitch = id
            return .none

        case .accountsDisclosureToggled, .switchAccountRequested, .switchAccountConfirmed, .switchAccountCancelled,
             .accountCardClosed, .accountCardAddAccountTapped,
             .accountCardServerChosen, .accountCardSheetDismissed, .accountCardSheetDidDismiss:
            return reduceAccountCard(&state, action)

        case .accountPanelChanged, .signOutButtonTapped, .cancelSignOutButtonTapped, .confirmSignOutButtonTapped,
             .switchAccountButtonTapped, .switchDiscardingChangesConfirmed, .switchDiscardingChangesCancelled,
             .addAccountButtonTapped, .removeAccountButtonTapped, .removeAccountCancelled, .removeAccountConfirmed,
             .delegate:
            return .none
        }
    }

    func reduceAccountCard(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .accountsDisclosureToggled:
            state.disclosure = state.disclosure.toggled
            return .none

        case let .switchAccountRequested(account):
            state.accountPendingSwitchConfirmation = account
            return .none

        case .switchAccountCancelled:
            state.accountPendingSwitchConfirmation = nil
            return .none

        case .switchAccountConfirmed:
            guard let account = state.accountPendingSwitchConfirmation else { return .none }
            state.accountPendingSwitchConfirmation = nil
            guard state.accounts.contains(where: { $0.id == account.id }) else { return .none }
            state.disclosure = .collapsed
            return .send(.switchAccountButtonTapped(account.id))

        case .accountCardClosed:
            state.card = .hidden
            return .none

        case .accountCardAddAccountTapped:
            state.card = .addAccount
            return .none

        case let .accountCardServerChosen(serverURL):
            state.card = .chosen(serverURL)
            return .none

        case .accountCardSheetDismissed:
            if state.card.isShown {
                state.card = .hidden
            }
            return .none

        case .accountCardSheetDidDismiss:
            guard case let .chosen(serverURL) = state.card else { return .none }
            state.card = .hidden
            return .send(.addAccountButtonTapped(on: serverURL))

        default:
            return .none
        }
    }
}
