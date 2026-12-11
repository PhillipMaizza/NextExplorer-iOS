import AuthClient
import ComposableArchitecture
import CoreModels
import Foundation

@Reducer
public struct SecondFactorFeature {
    public struct State: Equatable {
        var code: String
        var codeMode: LoginFormFeature.CodeMode
        var currentPage: LoginFormFeature.Page
        var submitPhase: LoginFormFeature.SubmitPhase
        var errorMessage: String?
        var invalidFieldsScope: LoginFormFeature.InvalidFieldScope?
        var focusedField: LoginFormFeature.FocusField?
        var serverURL: URL?
        var diagnostics: LoginDiagnostics
    }

    public enum Action: Equatable, Sendable {
        case codeEdited
        case toggleCodeModeTapped
        case codeSubmitButtonTapped
        case focusRequested
        case focusDelayElapsed
        case codeRejected(AuthClientError)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case signedIn(User, URL)
            case failed(AuthClientError)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.motionSpeed) var motionSpeed
    @Dependency(\.loginLogDate) var logDate

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceSecondFactor)
    }

    func reduceSecondFactor(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .codeEdited:
            return codeEdited(&state)

        case .toggleCodeModeTapped:
            state.codeMode = state.codeMode == .authenticator ? .recovery : .authenticator
            state.code = ""
            state.errorMessage = nil
            return .none

        case .codeSubmitButtonTapped:
            return submit(&state)

        case .focusRequested:
            state.focusedField = nil
            let clock = clock
            let motionSpeed = motionSpeed
            return .run { send in
                try await clock.waitForStep(LoginFormConstants.pageSettleDelay, speed: motionSpeed)
                await send(.focusDelayElapsed)
            }
            .cancellable(id: LoginFormFeature.CancelID.focusDelay, cancelInFlight: true)

        case .focusDelayElapsed:
            guard state.currentPage == .secondFactor else { return .none }
            state.focusedField = .code
            return .none

        case let .codeRejected(error):
            codeRejected(&state, error)
            return .send(.delegate(.failed(error)))

        case .delegate:
            return .none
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
                  state.submitPhase == .idle else { return .none }
            return .send(.codeSubmitButtonTapped)
        }
    }

    private func codeRejected(_ state: inout State, _ error: AuthClientError) {
        if error == .secondFactorExpired {
            state.code = ""
            state.codeMode = .authenticator
        }
        if error == .invalidCode, state.codeMode == .authenticator {
            state.code = ""
        }
    }

    private func submit(_ state: inout State) -> Effect<Action> {
        let code = state.code.trimmed
        guard state.currentPage == .secondFactor,
              state.submitPhase == .idle,
              !code.isEmpty,
              let url = state.serverURL
        else {
            return .none
        }
        state.submitPhase = .submitting
        state.errorMessage = nil
        state.invalidFieldsScope = nil
        state.diagnostics.record("code: sending, \(LoginDiagnostics.describe(code: code))", at: logDate())
        let authClient = authClient
        let clock = clock
        return .run { send in
            async let result = LoginFormFeature.result { try await authClient.loginTOTP(url, code) }
            try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
            switch await result {
            case let .success(user): await send(.delegate(.signedIn(user, url)))
            case let .failure(error): await send(.codeRejected(error))
            }
        }
        .cancellable(id: LoginFormFeature.CancelID.submit, cancelInFlight: true)
    }
}

extension LoginFormFeature.State {
    var secondFactorContext: SecondFactorFeature.State {
        get {
            SecondFactorFeature.State(
                code: code,
                codeMode: codeMode,
                currentPage: currentPage,
                submitPhase: submitPhase,
                errorMessage: errorMessage,
                invalidFieldsScope: invalidFieldsScope,
                focusedField: focusedField,
                serverURL: serverURL,
                diagnostics: diagnostics
            )
        }
        set {
            code = newValue.code
            codeMode = newValue.codeMode
            submitPhase = newValue.submitPhase
            errorMessage = newValue.errorMessage
            invalidFieldsScope = newValue.invalidFieldsScope
            focusedField = newValue.focusedField
            diagnostics = newValue.diagnostics
        }
    }
}
