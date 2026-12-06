import AuthClient
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import NetworkClient

enum LoginFormConstants {
    /// A real homelab call can resolve near instantly on a warm connection: hold the
    /// spinner up briefly so the loading animation is actually visible.
    static let minimumSpinnerDuration: Duration = .seconds(0.25)
    /// How long the green checkmark stays on screen before auto advancing to credentials.
    static let successDisplayDuration: Duration = .seconds(0.5)
    /// How long the red X stays on screen before the button reexpands so the user can retry.
    static let failureDisplayDuration: Duration = .seconds(1)
    /// How long an error message stays on screen before it clears itself.
    /// Upper bounds on what the fields accept, so a pathological paste (a whole document
    /// dropped into a field) can't reach a network call or a regex. The host cap is generous
    /// enough to survive a pasted `https://…:port/path` that `normalizedURL` then trims down;
    /// the final host is bounded to 253 (DNS max) by `normalizedURL` itself. Email follows
    /// RFC 5321's 254; the password cap is a sane ceiling well above any real passphrase.
    static let maxHostInputLength = 2048
    static let maxIdentifierLength = 254
    static let maxPasswordLength = 256
    /// A recovery code is ten characters with a dash; the cap only stops a pathological paste.
    static let maxRecoveryCodeLength = 32
}

@Reducer
public struct LoginFormFeature {
    /// Effect identities so a stale in flight call from a host/scheme the user has since
    /// abandoned can never land its result (or an auto advance) on the current screen.
    enum CancelID {
        case connectionTest
        case certificateLookup
        case successAdvance
        case failureRevert
        case submit
        case submitRevert
        case oidc
        case oidcSuccessAdvance
        case branding
    }

    public enum Action: Equatable, Sendable {
        case presentedChanged(Presented?)
        case schemeChanged(URLScheme)
        case hostChanged(String)
        case identifierChanged(String)
        case passwordChanged(String)
        case codeChanged(String)
        case toggleCodeModeTapped
        case togglePasswordVisibility
        case testConnectionButtonTapped
        case testConnectionResponse(Result<AuthStatus, AuthClientError>)
        case brandingLoaded(Branding)
        case advanceToCredentials
        case revertToIdle
        case revertSubmitToIdle
        case backButtonTapped
        case stepSelected(Page)
        case continueButtonTapped
        case secondFactorRequested
        case secondFactorBackButtonTapped
        case codeSubmitButtonTapped
        case submitSucceeded(User, URL)
        case submitFailed(AuthClientError)
        case ssoButtonTapped
        case oidcResponse(Result<User, AuthClientError>, URL)
        case accountAlreadyAdded(String)
        case clientCertificateButtonTapped
        case changeClientCertificateTapped
        case certificateInUseLoaded(ClientCertificateSummary)
        case clientCertificate(PresentationAction<ClientCertificateFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case authenticated(User, URL)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.loginLogDate) var logDate
    @Dependency(\.clientCertificateClient) var clientCertificateClient

    public init() {}

    /// The length of an authenticator app code, which the six boxes and the auto submit follow.
    static let authenticatorCodeLength = 6
    static let asciiDigits: Set<Character> = Set("0123456789")

    var now: Date {
        logDate()
    }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .presentedChanged(presented):
                state.presented = presented
                return .none

            case let .schemeChanged(scheme):
                // The address stays as typed: an IP infers http, and someone whose server wants
                // https on that IP (an mTLS proxy) taps https and keeps going. A typed prefix
                // would contradict the picker, so it goes.
                state.host = Self.strippingSchemePrefix(state.host)
                state.scheme = scheme
                state.isSchemeSetByUser = true
                state.resetConnection()
                return .concatenate(Self.cancelInFlightWork(), lookUpCertificateInUse(state))

            case let .hostChanged(rawText):
                let text = String(rawText.prefix(LoginFormConstants.maxHostInputLength))
                // The Mac text field reports its text again when the window's state changes, with
                // nothing edited. Treating that as a new address would cancel a connection test in
                // flight and drop the certificate offer.
                guard text != state.host else { return .none }
                state.host = text
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                if trimmed.isEmpty {
                    state.isSchemeSetByUser = false
                } else if trimmed.hasPrefix("http://") {
                    state.scheme = .http
                    state.isSchemeSetByUser = false
                } else if trimmed.hasPrefix("https://") {
                    state.scheme = .https
                    state.isSchemeSetByUser = false
                } else if !state.isSchemeSetByUser, let first = trimmed.first {
                    // A leading digit is an IP (a homelab box, so http); a hostname is a
                    // public server (so https). A LAN hostname that needs http is the one
                    // case the user fixes with the picker: and then it sticks.
                    state.scheme = first.isNumber ? .http : .https
                }
                state.resetConnection()
                return .concatenate(Self.cancelInFlightWork(), lookUpCertificateInUse(state))

            case let .identifierChanged(text):
                let identifier = String(text.prefix(LoginFormConstants.maxIdentifierLength))
                guard identifier != state.identifier else { return .none }
                state.identifier = identifier
                state.clearSubmitError()
                return .none

            case let .passwordChanged(text):
                let password = String(text.prefix(LoginFormConstants.maxPasswordLength))
                guard password != state.password else { return .none }
                state.password = password
                state.clearSubmitError()
                return .none

            case let .codeChanged(text):
                switch state.codeMode {
                case .recovery:
                    state.code = String(text.prefix(LoginFormConstants.maxRecoveryCodeLength))
                    return .none
                case .authenticator:
                    // Pasting "123 456" or "123-456" still lands as six digits.
                    state
                        .code = String(text.filter { Self.asciiDigits.contains($0) }
                            .prefix(Self.authenticatorCodeLength))
                    guard state.code.count == Self.authenticatorCodeLength,
                          state.submitPhase == .idle else { return .none }
                    return .send(.codeSubmitButtonTapped)
                }

            case .toggleCodeModeTapped:
                state.codeMode = state.codeMode == .authenticator ? .recovery : .authenticator
                state.code = ""
                state.errorMessage = nil
                return .none

            case .togglePasswordVisibility:
                state.passwordReveal.toggle()
                return .none

            case .secondFactorBackButtonTapped:
                state.currentPage = .credentials
                state.code = ""
                state.codeMode = .authenticator
                state.submitPhase = .idle
                state.clearError()
                return .merge(
                    .cancel(id: CancelID.submit),
                    .cancel(id: CancelID.submitRevert)
                )

            case .backButtonTapped:
                state.resetConnection()
                return .concatenate(Self.cancelInFlightWork(), lookUpCertificateInUse(state))

            case let .stepSelected(page):
                switch (state.currentPage, page) {
                case (.credentials, .server), (.secondFactor, .server):
                    return .send(.backButtonTapped)
                case (.secondFactor, .credentials):
                    return .send(.secondFactorBackButtonTapped)
                case (.server, .credentials) where !state.host.isEmpty:
                    return .send(.testConnectionButtonTapped)
                default:
                    return .none
                }

            case .testConnectionButtonTapped:
                guard let url = Self.normalizedURL(scheme: state.scheme, host: state.host) else {
                    state.connectionPhase = .failure
                    state.errorMessage = L10n.Login.errorInvalidServer
                    return Self.scheduleRevertToIdle(self.clock)
                }
                state.connectionPhase = .testing
                state.errorMessage = nil
                state.diagnostics.record("connecting: \(LoginDiagnostics.describe(server: url))", at: now)
                let authClient = authClient
                let clock = clock
                return .merge(
                    .cancel(id: CancelID.successAdvance),
                    .run { send in
                        async let statusResult = Self.result { try await authClient.fetchStatus(url) }
                        try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
                        await send(.testConnectionResponse(statusResult))
                    }
                    .cancellable(id: CancelID.connectionTest, cancelInFlight: true)
                )

            case let .testConnectionResponse(.success(status)):
                state.authStatus = status
                state.diagnostics.record(
                    "server status: password sign in \(status.isLocalEnabled ? "on" : "off"), single sign on \(status.isOIDCEnabled ? "on" : "off"), redirected to https \(status.isRedirectedToHTTPS)",
                    at: now
                )
                state.certificatePrompt = nil
                // The server sent http to https: sign in there directly, or the password is lost
                // in the redirect (and would travel unencrypted first).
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

            case let .testConnectionResponse(.failure(error)):
                state.connectionPhase = .failure
                state.authStatus = nil
                state.logError("server status", error, at: now)
                state.errorMessage = Self.message(for: error)
                state.certificatePrompt = Self.certificatePrompt(for: error, scheme: state.scheme, host: state.host)
                return .merge(
                    Self.scheduleRevertToIdle(clock),
                    lookUpCertificateInUse(state)
                )

            case .revertToIdle:
                state.connectionPhase = .idle
                return .none

            case .revertSubmitToIdle:
                state.submitPhase = .idle
                return .none

            case let .brandingLoaded(branding):
                state.branding = branding
                return .none

            case .advanceToCredentials:
                state.currentPage = .credentials
                return .none

            case .continueButtonTapped:
                guard state.authStatus?.isLocalEnabled == true,
                      let url = Self.normalizedURL(scheme: state.scheme, host: state.host)
                else {
                    return .none
                }
                let identifier = state.identifier.trimmingCharacters(in: .whitespacesAndNewlines)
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
                    // Hold the spinner up briefly so it reads even when the call resolves fast.
                    try? await clock.sleep(for: LoginFormConstants.minimumSpinnerDuration)
                    switch await result {
                    case let .success(user): await send(.submitSucceeded(user, url))
                    case .failure(.secondFactorRequired): await send(.secondFactorRequested)
                    case let .failure(error): await send(.submitFailed(error))
                    }
                }
                .cancellable(id: CancelID.submit, cancelInFlight: true)

            case .secondFactorRequested:
                state.logError("sign in", .secondFactorRequired, at: now)
                state.submitPhase = .idle
                state.code = ""
                state.codeMode = .authenticator
                state.currentPage = .secondFactor
                return .none

            case .codeSubmitButtonTapped:
                let code = state.code.trimmingCharacters(in: .whitespacesAndNewlines)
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

            case let .submitSucceeded(user, url):
                state.diagnostics.record("sign in: signed in", at: now)
                state.submitPhase = .success
                return handOff(clock, user, url, id: .successAdvance)

            case let .submitFailed(error):
                state.logError(state.currentPage == .secondFactor ? "code" : "sign in", error, at: now)
                state.submitPhase = .failure
                if error == .secondFactorExpired {
                    state.currentPage = .credentials
                    state.code = ""
                    state.codeMode = .authenticator
                }
                // Six boxes full of a wrong code would have to be erased one by one.
                if error == .invalidCode, state.codeMode == .authenticator {
                    state.code = ""
                }
                state.errorMessage = Self.message(for: error)
                state.invalidFieldsScope = (error == .invalidCredentials) ? .identifierAndPassword : nil
                return Self.scheduleSubmitRevert(clock)

            case .ssoButtonTapped:
                guard state.authStatus?.isOIDCEnabled == true,
                      state.oidcPhase == .idle,
                      let url = Self.normalizedURL(scheme: state.scheme, host: state.host)
                else {
                    return .none
                }
                state.oidcPhase = .authenticating
                state.diagnostics.record("single sign on: started", at: now)
                state.clearError()
                let authClient = authClient
                let browserSession = state.browserSession
                return .run { send in
                    await send(.oidcResponse(
                        Self.result { try await authClient.loginOIDC(url, browserSession) },
                        url
                    ))
                }
                .cancellable(id: CancelID.oidc, cancelInFlight: true)

            case let .oidcResponse(.success(user), url):
                state.oidcPhase = .success
                return handOff(clock, user, url, id: .oidcSuccessAdvance)

            case let .oidcResponse(.failure(error), _):
                state.oidcPhase = .idle
                // A user dismissing the web sheet is a cancellation, not a failure: leave the
                // screen as it was with no error banner.
                state.logError("single sign on", error, at: now)
                guard error != .oidcCancelled else { return .none }
                state.errorMessage = Self.message(for: error)
                return .none

            case let .accountAlreadyAdded(name):
                state.currentPage = .credentials
                state.code = ""
                state.submitPhase = .idle
                state.oidcPhase = .idle
                state.invalidFieldsScope = nil
                state.errorMessage = L10n.Login.errorAccountAlreadyAdded(name)
                return .none

            case .clientCertificateButtonTapped:
                guard let prompt = state.certificatePrompt else { return .none }
                state.clientCertificate = ClientCertificateFeature.State(origin: prompt.origin)
                return .none

            case let .clientCertificate(.presented(.delegate(.installed(summary)))):
                state.clientCertificate = nil
                state.certificatePrompt = nil
                state.certificateInUse = summary
                return .send(.testConnectionButtonTapped)

            case .clientCertificate(.presented(.delegate(.removed))):
                state.certificateInUse = nil
                return .none

            case .changeClientCertificateTapped:
                guard let origin = Self.origin(scheme: state.scheme, host: state.host) else { return .none }
                state.clientCertificate = ClientCertificateFeature.State(
                    origin: origin,
                    status: state.certificateInUse.map(ClientCertificateFeature.Status.installed) ?? .loading
                )
                return .none

            case let .certificateInUseLoaded(summary):
                state.certificateInUse = summary
                return .none

            case .clientCertificate:
                return .none

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$clientCertificate, action: \.clientCertificate) {
            ClientCertificateFeature()
        }
    }
}
