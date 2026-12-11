import AuthClient
import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import Foundation
import Localization
import NetworkClient

enum LoginFormConstants {
    static let pageSettleDelay: Duration = .seconds(0.4)
    /// A real homelab call can resolve near instantly on a warm connection: hold the
    /// spinner up briefly so the loading animation is actually visible.
    static let minimumSpinnerDuration: Duration = .seconds(0.25)
    static let successDisplayDuration: Duration = .seconds(0.5)
    static let keyboardDismissDuration: Duration = .seconds(0.25)
    static let invalidFieldsDuration: Duration = .seconds(2)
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
    enum CancelID: CaseIterable {
        case connectionTest
        case certificateLookup
        case successAdvance
        case failureRevert
        case submit
        case submitRevert
        case oidc
        case oidcSuccessAdvance
        case branding
        case logoFetch
        case errorReveal
        case focusDelay
        case keyboardSubmit
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case serverInfoButtonTapped
        case diagnosticsButtonTapped
        case serverPageAppeared
        case credentialsPageAppeared(isLocked: Bool)
        case credentialsFocusDelayElapsed(isLocked: Bool)
        case secondFactorFocusRequested
        case secondFactorFocusDelayElapsed
        case submitAfterKeyboardDismissed(KeyboardSubmission)
        case errorRevealed(String)
        case invalidFieldHighlightExpired
        case logoLoaded(Data)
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
        case advanceToSecondFactor
        case secondFactorBackButtonTapped
        case codeSubmitButtonTapped
        case submitSucceeded(User, URL)
        case submitFailed(AuthClientError)
        case ssoButtonTapped
        case oidcResponse(Result<User, AuthClientError>, URL)
        case accountAlreadyAdded(String)
        case clientCertificateButtonTapped
        case changeClientCertificateTapped
        case certificateInUseLoaded(ClientCertificateSummary?)
        case clientCertificate(PresentationAction<ClientCertificateFeature.Action>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case authenticated(User, URL)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.motionSpeed) var motionSpeed
    @Dependency(\.loginLogDate) var logDate
    @Dependency(\.clientCertificateClient) var clientCertificateClient
    @Dependency(\.localNetworkPrimer) var localNetworkPrimer
    @Dependency(\.networkClient) var networkClient

    public init() {}

    var now: Date {
        logDate()
    }

    public var body: some ReducerOf<Self> {
        CombineReducers {
            fieldAndActionReducers
        }
        .onChange(of: \.errorMessage) { _, errorMessage in
            Reduce { state, _ in errorMessageChanged(&state, to: errorMessage) }
        }
        .ifLet(\.$clientCertificate, action: \.clientCertificate) {
            ClientCertificateFeature()
        }
    }

    @ReducerBuilder<State, Action>
    private var fieldAndActionReducers: some ReducerOf<Self> {
        BindingReducer()
            .onChange(of: \.host) { previousHost, editedHost in
                Reduce { state, _ in hostEdited(&state, previous: previousHost, editedText: editedHost) }
            }
            .onChange(of: \.identifier) { previousIdentifier, editedIdentifier in
                Reduce { state, _ in credentialEdited(&state, \.identifier, previousIdentifier, editedIdentifier) }
            }
            .onChange(of: \.password) { previousPassword, editedPassword in
                Reduce { state, _ in credentialEdited(&state, \.password, previousPassword, editedPassword) }
            }

        Reduce { state, action in
            switch action {
            case .binding(\.scheme):
                // The address stays as typed: an IP infers http, and someone whose server wants
                // https on that IP (an mTLS proxy) taps https and keeps going. A typed prefix
                // would contradict the picker, so it goes.
                state.host = Self.strippingSchemePrefix(state.host)
                state.isSchemeSetByUser = true
                state.resetConnection()
                return .concatenate(Self.cancelInFlightWork(), lookUpCertificateInUse(state))

            case .binding(\.code):
                return codeEdited(&state)

            case .binding:
                return .none

            case .serverInfoButtonTapped:
                state.presented = .serverInfo
                return .none

            case .diagnosticsButtonTapped:
                state.presented = .diagnostics
                return .none

            case .serverPageAppeared:
                return .run { [localNetworkPrimer] _ in localNetworkPrimer() }

            case let .credentialsPageAppeared(isLocked):
                return credentialsPageAppeared(state, isLocked: isLocked)

            case let .credentialsFocusDelayElapsed(isLocked):
                credentialsFocusDelayElapsed(&state, isLocked: isLocked)
                return .none

            case .secondFactorFocusRequested:
                state.focusedField = nil
                return focusAfterPageSettles(.secondFactorFocusDelayElapsed)

            case .secondFactorFocusDelayElapsed:
                guard state.currentPage == .secondFactor else { return .none }
                state.focusedField = .code
                return .none

            case let .submitAfterKeyboardDismissed(submission):
                return submitAfterKeyboardDismissed(submission)

            case let .errorRevealed(message):
                return errorRevealed(&state, message: message)

            case .invalidFieldHighlightExpired:
                state.invalidFieldHighlight = .none
                return .none

            case let .logoLoaded(imageData):
                state.logoImageData = imageData
                return .none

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
                return statusReceived(&state, status)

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
                state.logoImageData = nil
                return fetchLogo(branding, state)

            case .advanceToCredentials:
                state.currentPage = .credentials
                return .none

            case .continueButtonTapped:
                return passwordSubmitted(&state)

            case .secondFactorRequested:
                state.logError("sign in", .secondFactorRequired, at: now)
                state.submitPhase = .codeRequired
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: LoginFormConstants.successDisplayDuration)
                    await send(.advanceToSecondFactor)
                }
                .cancellable(id: CancelID.successAdvance, cancelInFlight: true)

            case .advanceToSecondFactor:
                state.submitPhase = .idle
                state.code = ""
                state.codeMode = .authenticator
                state.currentPage = .secondFactor
                return .none

            case .codeSubmitButtonTapped:
                return codeSubmitted(&state)

            case let .submitSucceeded(user, url):
                state.diagnostics.record("sign in: signed in", at: now)
                state.submitPhase = .success
                return handOff(clock, user, url, id: .successAdvance)

            case let .submitFailed(error):
                return submitFailed(&state, error)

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
    }
}
