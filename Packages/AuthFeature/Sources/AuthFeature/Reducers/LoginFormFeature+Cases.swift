import AuthClient
import ComposableArchitecture
import CoreModels
import Foundation
import Localization

extension LoginFormFeature {
    func hostChanged(_ state: inout State, _ rawText: String) -> Effect<Action> {
        let text = String(rawText.prefix(LoginFormConstants.maxHostInputLength))
        guard text != state.host else { return .none }
        state.host = text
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
        state.resetConnection()
        return .concatenate(Self.cancelInFlightWork(), lookUpCertificateInUse(state))
    }

    func codeChanged(_ state: inout State, _ text: String) -> Effect<Action> {
        switch state.codeMode {
        case .recovery:
            state.code = String(text.prefix(LoginFormConstants.maxRecoveryCodeLength))
            return .none
        case .authenticator:
            state.code = String(text.filter { Self.asciiDigits.contains($0) }.prefix(Self.authenticatorCodeLength))
            guard state.code.count == Self.authenticatorCodeLength, state.submitPhase == .idle else { return .none }
            return .send(.codeSubmitButtonTapped)
        }
    }

    func statusReceived(_ state: inout State, _ status: AuthStatus) -> Effect<Action> {
        state.authStatus = status
        state.diagnostics.record(
            "server status: password sign in \(status.isLocalEnabled ? "on" : "off"), single sign on \(status.isOIDCEnabled ? "on" : "off"), redirected to https \(status.isRedirectedToHTTPS)",
            at: now
        )
        state.certificatePrompt = nil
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
        return .run { send in
            async let result = Self.result { try await authClient.login(url, identifier, password) }
            try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
            switch await result {
            case let .success(user): await send(.submitSucceeded(user, url))
            case .failure(.secondFactorRequired): await send(.secondFactorRequested)
            case let .failure(error): await send(.submitFailed(error))
            }
        }
        .cancellable(id: CancelID.submit, cancelInFlight: true)
    }

    func codeSubmitted(_ state: inout State) -> Effect<Action> {
        let code = state.code.trimmed
        guard state.currentPage == .secondFactor,
              state.submitPhase == .idle,
              !code.isEmpty,
              let url = Self.normalizedURL(scheme: state.scheme, host: state.host)
        else {
            return .none
        }
        state.submitPhase = .submitting
        state.clearError()
        state.diagnostics.record("code: sending, \(LoginDiagnostics.describe(code: code))", at: now)
        let authClient = authClient
        let clock = clock
        return .run { send in
            async let result = Self.result { try await authClient.loginTOTP(url, code) }
            try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
            switch await result {
            case let .success(user): await send(.submitSucceeded(user, url))
            case let .failure(error): await send(.submitFailed(error))
            }
        }
        .cancellable(id: CancelID.submit, cancelInFlight: true)
    }

    func submitFailed(_ state: inout State, _ error: AuthClientError) -> Effect<Action> {
        state.logError(state.currentPage == .secondFactor ? "code" : "sign in", error, at: now)
        state.submitPhase = .failure
        if error == .secondFactorExpired {
            state.currentPage = .credentials
            state.code = ""
            state.codeMode = .authenticator
        }
        if error == .invalidCode, state.codeMode == .authenticator {
            state.code = ""
        }
        state.errorMessage = Self.message(for: error)
        switch error {
        case .invalidCredentials: state.invalidFieldsScope = .identifierAndPassword
        case .sessionExpired: state.invalidFieldsScope = .password
        default: state.invalidFieldsScope = nil
        }
        return Self.scheduleSubmitRevert(clock)
    }
}
