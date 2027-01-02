import AuthClient
import ComposableArchitecture
import CoreModels
import Foundation
import NXTFoundation

@Reducer
public struct SecondFactorFeature {
    @ObservableState
    public struct State: Equatable, Sendable {
        var serverURL: URL?
        var code: String
        var codeMode: LoginFormFeature.CodeMode
        var phase: LoginFormFeature.SubmitPhase
        var isCodeFocused: Bool

        public init(
            serverURL: URL? = nil,
            code: String = "",
            codeMode: LoginFormFeature.CodeMode = .authenticator,
            phase: LoginFormFeature.SubmitPhase = .idle,
            isCodeFocused: Bool = false
        ) {
            self.serverURL = serverURL
            self.code = code
            self.codeMode = codeMode
            self.phase = phase
            self.isCodeFocused = isCodeFocused
        }

        var canSubmit: Bool {
            guard phase == .idle else { return false }
            return switch codeMode {
            case .authenticator:
                CredentialRules.authenticatorCode(code).count == CredentialRules.authenticatorCodeLength
            case .recovery: !code.trimmed.isEmpty
            }
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case opened(URL)
        case closed
        case toggleCodeModeButtonTapped
        case codeSubmitButtonTapped
        case focusRequested
        case focusDelayElapsed
        case failureDisplayElapsed
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case signedIn(User, URL)
            case failed(AuthClientError)
        }
    }

    enum CancelID: CaseIterable {
        case submit
        case failureDisplay
        case focusDelay
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.motionSpeed) var motionSpeed

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding(\.code):
                return codeEdited(&state)

            case .binding:
                return .none

            case let .opened(serverURL):
                state = State(serverURL: serverURL)
                return .none

            case .closed:
                return .merge(CancelID.allCases.map { .cancel(id: $0) })

            case .toggleCodeModeButtonTapped:
                guard state.phase != .submitting else { return .none }
                state.codeMode = state.codeMode.toggled
                state.code = ""
                return .none

            case .codeSubmitButtonTapped:
                return submit(&state)

            case .focusRequested:
                state.isCodeFocused = false
                return LoginFormFeature.afterPageSettles(.focusDelayElapsed, clock: clock, motionSpeed: motionSpeed)
                    .cancellable(id: CancelID.focusDelay, cancelInFlight: true)

            case .focusDelayElapsed:
                guard state.serverURL != nil else { return .none }
                state.isCodeFocused = true
                return .none

            case .failureDisplayElapsed:
                state.phase = .idle
                return .none

            case .delegate(.signedIn):
                state.phase = .success
                return .none

            case let .delegate(.failed(error)):
                return codeRefused(&state, error)
            }
        }
    }

    private func codeEdited(_ state: inout State) -> Effect<Action> {
        switch state.codeMode {
        case .recovery:
            state.code = String(state.code.prefix(LoginFormConstants.maxRecoveryCodeLength))
            return .none
        case .authenticator:
            state.code = CredentialRules.authenticatorCode(state.code)
            guard state.code.count == CredentialRules.authenticatorCodeLength,
                  state.phase == .idle else { return .none }
            return .send(.codeSubmitButtonTapped)
        }
    }

    private func codeRefused(_ state: inout State, _ error: AuthClientError) -> Effect<Action> {
        if error == .secondFactorExpired {
            state = State()
            return .none
        }
        state.phase = .failure
        if error == .invalidCode, state.codeMode == .authenticator {
            state.code = ""
        }
        return LoginFormFeature.afterFailureDisplay(.failureDisplayElapsed, clock: clock)
            .cancellable(id: CancelID.failureDisplay, cancelInFlight: true)
    }

    private func submit(_ state: inout State) -> Effect<Action> {
        let code = state.code.trimmed
        guard state.canSubmit, let url = state.serverURL else { return .none }
        state.phase = .submitting
        let authClient = authClient
        let clock = clock
        return .run { send in
            switch await LoginFormFeature.resultAfterMinimumSpinner(
                clock: clock,
                { try await authClient.loginTOTP(url, code) }
            ) {
            case let .success(user): await send(.delegate(.signedIn(user, url)))
            case let .failure(error): await send(.delegate(.failed(error)))
            }
        }
        .cancellable(id: CancelID.submit, cancelInFlight: true)
    }
}
