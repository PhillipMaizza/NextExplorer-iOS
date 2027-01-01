import AuthClient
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
        case submitAfterKeyboardDismissed(KeyboardSubmission)
        case errorRevealed(String)
        case logoLoaded(Data)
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
        case submitSucceeded(User, URL)
        case submitFailed(AuthClientError)
        case ssoButtonTapped
        case oidcResponse(Result<User, AuthClientError>, URL)
        case accountAlreadyAdded(AccountSummary)
        case switchAccountButtonTapped
        case changeClientCertificateButtonTapped
        case secondFactor(SecondFactorFeature.Action)
        case certificate(LoginCertificateFeature.Action)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case authenticated(User, URL)
            case switchAccountRequested(String)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.motionSpeed) var motionSpeed
    @Dependency(\.loginLogDate) var logDate
    @Dependency(\.localNetworkPrimer) var localNetworkPrimer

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
    }

    @ReducerBuilder<State, Action>
    private var fieldAndActionReducers: some ReducerOf<Self> {
        Scope(state: \.certificate, action: \.certificate) {
            LoginCertificateFeature()
        }
        Scope(state: \.secondFactor, action: \.secondFactor) {
            SecondFactorFeature()
        }
        .onChange(of: \.secondFactor.codeMode) { _, _ in
            Reduce { state, _ in
                state.errorMessage = nil
                return .none
            }
        }
        .onChange(of: \.secondFactor.phase) { _, phase in
            Reduce { state, _ in
                codeCheckStarted(&state, phase: phase)
                return .none
            }
        }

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
                state.schemeChoice = .chosen(state.scheme)
                return resetConnection(&state)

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

            case let .submitAfterKeyboardDismissed(submission):
                return submitAfterKeyboardDismissed(submission)

            case let .errorRevealed(message):
                return errorRevealed(&state, message: message)

            case let .logoLoaded(imageData):
                state.logoImageData = imageData
                return .none

            case .togglePasswordVisibility:
                state.passwordReveal.toggle()
                return .none

            case .secondFactorBackButtonTapped:
                let closesCodePage = closeSecondFactor(&state)
                state.currentPage = .credentials
                state.clearError()
                return closesCodePage

            case .backButtonTapped:
                return resetConnection(&state)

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
                    state.invalidFieldsScope = .address
                    return Self.scheduleRevertToIdle(self.clock)
                }
                state.connectionPhase = .testing
                state.clearError()
                state.diagnostics.record("connecting: \(LoginDiagnostics.describe(server: url))", at: now)
                let authClient = authClient
                let clock = clock
                return .merge(
                    .cancel(id: CancelID.successAdvance),
                    .run { send in
                        await send(.testConnectionResponse(
                            Self.resultAfterMinimumSpinner(clock: clock) { try await authClient.fetchStatus(url) }
                        ))
                    }
                    .cancellable(id: CancelID.connectionTest, cancelInFlight: true)
                )

            case let .testConnectionResponse(.success(status)):
                return statusReceived(&state, status)

            case let .testConnectionResponse(.failure(error)):
                state.connectionPhase = .failure
                state.authStatus = nil
                state.logError("server status", error, at: now)
                state.errorMessage = Self.message(for: error, on: state.messagePage)
                state.invalidFieldsScope = error.isUnreachable ? .address : nil
                state.certificate.prompt = Self.certificatePrompt(for: error, scheme: state.scheme, host: state.host)
                return .merge(
                    Self.scheduleRevertToIdle(clock),
                    lookUpCertificateInUse(state),
                    Self.offerCertificate(for: error)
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
                return Self.after(
                    clock, LoginFormConstants.successDisplayDuration, send: .advanceToSecondFactor, id: .successAdvance
                )

            case .advanceToSecondFactor:
                state.submitPhase = .idle
                state.currentPage = .secondFactor
                guard let serverURL = state.serverURL else { return .none }
                return .send(.secondFactor(.opened(serverURL)))

            case let .submitSucceeded(user, url):
                state.submitPhase = .success
                return signedIn(&state, user, url)

            case let .secondFactor(.delegate(.signedIn(user, url))):
                return signedIn(&state, user, url)

            case let .secondFactor(.delegate(.failed(error))):
                return codeRefused(&state, error)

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
                state.errorMessage = Self.message(for: error, on: state.messagePage)
                return .none

            case .switchAccountButtonTapped:
                guard let account = state.alreadyAdded else { return .none }
                return .send(.delegate(.switchAccountRequested(account.id)))

            case let .accountAlreadyAdded(account):
                let closesCodePage = closeSecondFactor(&state)
                state.currentPage = .credentials
                state.submitPhase = .idle
                state.oidcPhase = .idle
                state.invalidFieldsScope = nil
                state.alreadyAdded = account
                state.errorMessage = L10n.Login.errorAccountAlreadyAdded(account.displayName)
                return closesCodePage

            case .changeClientCertificateButtonTapped:
                guard let origin = Self.origin(scheme: state.scheme, host: state.host) else { return .none }
                return .send(.certificate(.changeButtonTapped(origin)))

            case .certificate(.delegate(.installed)), .certificate(.delegate(.serverTrusted)):
                return .send(.testConnectionButtonTapped)

            case .certificate(.delegate(.serverTrustFailed)):
                state.errorMessage = L10n.Login.errorKeychain
                return .none

            case .certificate, .secondFactor:
                return .none

            case .delegate:
                return .none
            }
        }
    }
}
