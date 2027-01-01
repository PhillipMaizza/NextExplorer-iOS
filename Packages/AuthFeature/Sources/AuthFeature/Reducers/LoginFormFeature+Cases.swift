import AuthClient
import ComposableArchitecture
import CoreModels
import Foundation
import Localization

extension LoginFormFeature {
    func hostEdited(_ state: inout State, previous: String, editedText: String) -> Effect<Action> {
        let text = String(editedText.prefix(LoginFormConstants.maxHostInputLength))
        state.host = text
        guard text != previous else { return .none }
        let trimmed = text.trimmed.lowercased()
        if trimmed.isEmpty {
            state.isSchemeSetByUser = false
        } else if trimmed.hasPrefix("http://") {
            state.scheme = .http
            state.isSchemeSetByUser = false
        } else if trimmed.hasPrefix("https://") {
            state.scheme = .https
            state.isSchemeSetByUser = false
        } else if !state.isSchemeSetByUser, let first = trimmed.first {
            state.scheme = first.isNumber ? .http : .https
        }
        return resetConnection(&state)
    }

    func statusReceived(_ state: inout State, _ status: AuthStatus) -> Effect<Action> {
        state.authStatus = status
        state.diagnostics.record(
            "server status: password sign in \(status.isLocalEnabled ? "on" : "off"), single sign on \(status.isOIDCEnabled ? "on" : "off"), redirected to https \(status.isRedirectedToHTTPS)",
            at: now
        )
        state.certificate.prompt = nil
        if status.isRedirectedToHTTPS {
            state.scheme = .https
            if let host = Self.hostText(state.host, port: status.redirectedPort) {
                state.host = host
            }
        }
        let clock = clock
        guard status.isLocalEnabled || status.isOIDCEnabled else {
            state.connectionPhase = .failure
            state.errorMessage = Self.message(for: .noAuthMethodsEnabled)
            return Self.scheduleRevertToIdle(clock)
        }
        state.connectionPhase = .success
        return .merge(
            .run { send in
                try await clock.sleep(for: LoginFormConstants.successDisplayDuration)
                await send(.advanceToCredentials)
            }
            .cancellable(id: CancelID.successAdvance, cancelInFlight: true),
            lookUpCertificateInUse(state),
            fetchBranding(state)
        )
    }

    func passwordSubmitted(_ state: inout State) -> Effect<Action> {
        guard state.submitPhase != .success,
              state.submitPhase != .codeRequired,
              state.authStatus?.isLocalEnabled == true,
              let url = Self.normalizedURL(scheme: state.scheme, host: state.host)
        else {
            return .none
        }
        let identifier = state.identifier.trimmed
        state.submitPhase = .submitting
        state.clearError()
        let password = state.password
        state.diagnostics.record(
            "sign in: sending, name \(LoginDiagnostics.describe(identifier: state.identifier)), password \(LoginDiagnostics.describe(password: password))",
            at: now
        )
        let authClient = authClient
        let clock = clock
        return .merge(
            .cancel(id: CancelID.submitRevert),
            .run { send in
                switch await Self.resultAfterMinimumSpinner(
                    clock: clock,
                    { try await authClient.login(url, identifier, password) }
                ) {
                case let .success(user): await send(.submitSucceeded(user, url))
                case .failure(.secondFactorRequired): await send(.secondFactorRequested)
                case let .failure(error): await send(.submitFailed(error))
                }
            }
            .cancellable(id: CancelID.submit, cancelInFlight: true)
        )
    }

    func signedIn(_ state: inout State, _ user: User, _ url: URL) -> Effect<Action> {
        state.diagnostics.record("sign in: signed in", at: now)
        return handOff(clock, user, url, id: .successAdvance)
    }

    func submitFailed(_ state: inout State, _ error: AuthClientError) -> Effect<Action> {
        showFailure(&state, error, step: "sign in")
        state.submitPhase = .failure
        return Self.scheduleSubmitRevert(clock)
    }

    func codeRefused(_ state: inout State, _ error: AuthClientError) -> Effect<Action> {
        showFailure(&state, error, step: "code")
        guard error == .secondFactorExpired else { return .none }
        state.currentPage = .credentials
        state.submitPhase = .failure
        return Self.scheduleSubmitRevert(clock)
    }

    private func showFailure(_ state: inout State, _ error: AuthClientError, step: String) {
        state.logError(step, error, at: now)
        state.errorMessage = Self.message(for: error)
        switch error {
        case .invalidCredentials: state.invalidFieldsScope = .identifierAndPassword
        case .sessionExpired: state.invalidFieldsScope = .password
        default: state.invalidFieldsScope = nil
        }
    }

    func codeCheckStarted(_ state: inout State, phase: SubmitPhase) {
        guard phase == .submitting else { return }
        state.clearError()
        state.diagnostics.record(
            "code: sending, \(LoginDiagnostics.describe(code: state.secondFactor.code.trimmed))",
            at: now
        )
    }

    func resetConnection(_ state: inout State) -> Effect<Action> {
        let closesCodePage = closeSecondFactor(&state)
        state.resetConnection()
        return .concatenate(Self.cancelInFlightWork(), closesCodePage, lookUpCertificateInUse(state))
    }

    func closeSecondFactor(_ state: inout State) -> Effect<Action> {
        let wasOpen = state.secondFactor.serverURL != nil
        state.secondFactor = SecondFactorFeature.State()
        return wasOpen ? .send(.secondFactor(.closed)) : .none
    }

    func errorMessageChanged(_ state: inout State, to errorMessage: String?) -> Effect<Action> {
        guard let errorMessage, !errorMessage.isEmpty else {
            state.displayedErrorMessage = nil
            state.invalidFieldHighlight = .none
            return .cancel(id: CancelID.errorReveal)
        }
        return Self.afterPageSettles(.errorRevealed(errorMessage), clock: clock, motionSpeed: motionSpeed)
            .cancellable(id: CancelID.errorReveal, cancelInFlight: true)
    }

    func errorRevealed(_ state: inout State, message: String) -> Effect<Action> {
        state.displayedErrorMessage = message
        guard state.currentPage == .credentials else { return .none }
        state.invalidFieldHighlight = InvalidFieldHighlight(scope: state.invalidFieldsScope)
        let clock = clock
        return .run { send in
            try await clock.sleep(for: LoginFormConstants.invalidFieldsDuration)
            await send(.invalidFieldHighlightExpired)
        }
        .cancellable(id: CancelID.errorReveal, cancelInFlight: true)
    }

    func credentialsPageAppeared(_ state: State, isLocked: Bool) -> Effect<Action> {
        guard state.authStatus?.isLocalEnabled == true else { return .none }
        return focusAfterPageSettles(.credentialsFocusDelayElapsed(isLocked: isLocked))
    }

    func credentialsFocusDelayElapsed(_ state: inout State, isLocked: Bool) {
        guard state.currentPage == .credentials else { return }
        state.focusedField = isLocked || !state.identifier.isEmpty ? .password : .identifier
    }

    func submitAfterKeyboardDismissed(_ submission: KeyboardSubmission) -> Effect<Action> {
        let clock = clock
        let motionSpeed = motionSpeed
        return .run { send in
            try await clock.waitForStep(LoginFormConstants.keyboardDismissDuration, speed: motionSpeed)
            await send(submission.action)
        }
        .cancellable(id: CancelID.keyboardSubmit)
    }

    func credentialEdited(
        _ state: inout State,
        _ field: WritableKeyPath<State, String>,
        _ previous: String,
        _ editedText: String
    ) -> Effect<Action> {
        let limit = field == \State.identifier
            ? LoginFormConstants.maxIdentifierLength
            : LoginFormConstants.maxPasswordLength
        state[keyPath: field] = String(editedText.prefix(limit))
        guard state[keyPath: field] != previous else { return .none }
        state.clearSubmitError()
        return .none
    }
}
