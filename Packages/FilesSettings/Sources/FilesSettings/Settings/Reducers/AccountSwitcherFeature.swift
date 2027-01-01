import ComposableArchitecture
import CoreModels
import Foundation

@Reducer
public struct AccountSwitcherFeature {
    @ObservableState
    public struct State: Equatable {
        var accountChange = SettingsFeature.State.AccountChange.idle
        public var accountPanel = SettingsFeature.State.AccountPanel.closed
        var accountPendingRemoval: AccountSummary?
        var accountPendingSwitch: String?
        var card = AccountCardPhase.hidden
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []

        var isSigningOut: Bool {
            accountChange == .signingOut || accountChange == .leaving
        }

        var isConfirmingSignOut: Bool {
            [.confirmingSignOut, .signingOut, .signOutFailed].contains(accountChange)
        }

        public var hasAccountChangeFailed: Bool {
            accountChange == .failed || accountChange == .signOutFailed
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
        case changeFailed
        case failureCleared
        case changeResolved
        case lastAccountLeft
        case switchDiscardPrompted(String)
        case accountCardOpened
        case accountCardClosed
        case accountCardAddAccountTapped
        case accountCardBackTapped
        case accountCardPicked(AccountCardPhase.Pick)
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
            case .idle, .signingOut, .leaving, .failed: break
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

        case .changeFailed:
            state.accountChange = state.accountChange == .signingOut ? .signOutFailed : .failed
            return .none

        case .failureCleared:
            switch state.accountChange {
            case .failed: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .confirmingSignOut
            case .idle, .confirmingSignOut, .signingOut, .leaving: break
            }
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

        case .accountCardOpened, .accountCardClosed, .accountCardAddAccountTapped, .accountCardBackTapped,
             .accountCardPicked, .accountCardSheetDismissed, .accountCardSheetDidDismiss:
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
        case .accountCardOpened, .accountCardBackTapped:
            state.card = .switcher
            return .none

        case .accountCardClosed:
            state.card = .hidden
            return .none

        case .accountCardAddAccountTapped:
            state.card = .addAccount
            return .none

        case let .accountCardPicked(pick):
            state.card = .picked(pick)
            return .none

        case .accountCardSheetDismissed:
            if state.card.isShown {
                state.card = .hidden
            }
            return .none

        case .accountCardSheetDidDismiss:
            guard case let .picked(pick) = state.card else { return .none }
            state.card = .hidden
            switch pick {
            case let .account(id): return .send(.switchAccountButtonTapped(id))
            case let .server(serverURL): return .send(.addAccountButtonTapped(on: serverURL))
            case let .remove(account): return .send(.removeAccountButtonTapped(account))
            case .signOut: return .send(.signOutButtonTapped)
            }

        default:
            return .none
        }
    }
}
