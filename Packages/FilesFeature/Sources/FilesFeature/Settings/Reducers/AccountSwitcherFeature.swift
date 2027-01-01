import ComposableArchitecture
import CoreModels
import Foundation

@Reducer
public struct AccountSwitcherFeature {
    public struct State: Equatable {
        var accountChange: SettingsFeature.State.AccountChange
        var accountPanel: SettingsFeature.State.AccountPanel
        var accountPendingRemoval: AccountSummary?
        var accountPendingSwitch: String?
        @Shared(.inMemory(AccountSummary.sharedKey)) var accounts: [AccountSummary] = []
    }

    public enum Action: Equatable, Sendable {
        case accountPanelChanged(SettingsFeature.State.AccountPanel)
        case signOutButtonTapped
        case cancelSignOutTapped
        case confirmSignOutTapped
        case switchAccountTapped(String)
        case switchDiscardingChangesConfirmed
        case switchDiscardingChangesCancelled
        case addAccountTapped(on: URL?)
        case removeAccountTapped(AccountSummary)
        case removeAccountCancelled
        case removeAccountConfirmed
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signOut
            case switchRequested(String)
            case switchAccount(String)
            case removeAccount(String)
            case addAccountRequested(on: URL?)
        }
    }

    public init() {}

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

        case .cancelSignOutTapped:
            switch state.accountChange {
            case .confirmingSignOut: state.accountChange = .idle
            case .signOutFailed: state.accountChange = .failed
            case .idle, .signingOut, .leaving, .failed: break
            }
            return .none

        case .confirmSignOutTapped:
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
        case let .switchAccountTapped(id):
            guard state.accounts.first(where: { $0.id == id })?.isActive != true else { return .none }
            return .send(.delegate(.switchRequested(id)))

        case .switchDiscardingChangesConfirmed:
            guard let id = state.accountPendingSwitch else { return .none }
            state.accountPendingSwitch = nil
            return .send(.delegate(.switchAccount(id)))

        case .switchDiscardingChangesCancelled:
            state.accountPendingSwitch = nil
            return .none

        case let .addAccountTapped(serverURL):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .removeAccountTapped(account):
            state.accountPendingRemoval = account
            return .none

        case .removeAccountCancelled:
            state.accountPendingRemoval = nil
            return .none

        case .removeAccountConfirmed:
            guard let id = state.accountPendingRemoval?.id else { return .none }
            state.accountPendingRemoval = nil
            return .send(.delegate(.removeAccount(id)))

        case .accountPanelChanged, .signOutButtonTapped, .cancelSignOutTapped, .confirmSignOutTapped, .delegate:
            return .none
        }
    }
}

extension SettingsFeature.State {
    var accountContext: AccountSwitcherFeature.State {
        get {
            AccountSwitcherFeature.State(
                accountChange: accountChange,
                accountPanel: accountPanel,
                accountPendingRemoval: accountPendingRemoval,
                accountPendingSwitch: accountPendingSwitch
            )
        }
        set {
            accountChange = newValue.accountChange
            accountPanel = newValue.accountPanel
            accountPendingRemoval = newValue.accountPendingRemoval
            accountPendingSwitch = newValue.accountPendingSwitch
        }
    }
}
