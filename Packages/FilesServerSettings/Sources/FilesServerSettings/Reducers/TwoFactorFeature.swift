import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

/// The signed in account turning a second factor on or off, mirroring the web client's two factor
/// settings. Turning it on draws a secret (`POST /api/auth/totp/start`), shows it as a QR code and a
/// key, and only switches on once a code from the authenticator app proves it holds the same
/// secret (`POST /api/auth/totp/confirm`), which also hands over the first recovery codes.
/// Afterwards new recovery codes and turning it off both ask for the account password.
@Reducer
public struct TwoFactorFeature {
    struct QRCode: Equatable, Sendable {
        enum Display: Equatable, Sendable {
            case hidden
            case shown

            var toggled: Self {
                switch self {
                case .hidden: .shown
                case .shown: .hidden
                }
            }
        }

        var png: Data?
        var display: Display = .hidden
    }

    /// Where the screen is. One phase rather than a handful of flags, so it can't be two things.
    enum Phase: Equatable, Sendable {
        case loading
        case failed(String)
        case off
        case on(recoveryCodesLeft: Int)
        /// The secret is on screen and the next step is a code from the authenticator app.
        case enrolling(TwoFactorSetup, qrCode: QRCode = QRCode())
        /// Shown once, right after turning it on or drawing new codes.
        case showingRecoveryCodes([String])
    }

    enum LeavingCodes: Equatable, Sendable {
        case notAsked
        case asking
    }

    enum PasswordAction: Equatable, Sendable {
        case newRecoveryCodes
        case turnOff
    }

    struct PasswordPrompt: Equatable, Sendable {
        var action: PasswordAction
        var password = ""

        init(action: PasswordAction) {
            self.action = action
        }
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var phase: Phase = .loading
        var code = ""
        /// One request in flight at a time: the screen has a single action under way.
        var isWorking = false
        var errorMessage: String?
        var passwordPrompt: PasswordPrompt?
        var leavingCodes: LeavingCodes = .notAsked

        init(serverURL: URL, phase: Phase = .loading) {
            self.serverURL = serverURL
            self.phase = phase
        }

        var isEnrolling: Bool {
            if case .enrolling = phase { true } else { false }
        }

        var qrCode: QRCode {
            get {
                if case let .enrolling(_, qrCode) = phase { qrCode } else { QRCode() }
            }
            set {
                guard case let .enrolling(setup, _) = phase else { return }
                phase = .enrolling(setup, qrCode: newValue)
            }
        }

        var isShowingRecoveryCodes: Bool {
            if case .showingRecoveryCodes = phase { true } else { false }
        }

        var promptPassword: String {
            get { passwordPrompt?.password ?? "" }
            set { passwordPrompt?.password = newValue }
        }

        var isPasswordPromptConfirmEnabled: Bool {
            guard let prompt = passwordPrompt else { return false }
            return !prompt.password.isEmpty && !isWorking
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case task
        case retryButtonTapped
        case statusResponse(Result<TwoFactorStatus, FilesClientError>)
        case turnOnButtonTapped
        case setupResponse(Result<TwoFactorSetup, FilesClientError>)
        case qrCodeRendered(Data?)
        case qrCodeToggled
        case codeChanged(String)
        case confirmButtonTapped
        case confirmResponse(Result<[String], FilesClientError>)
        case cancelSetupButtonTapped
        case recoveryCodesDoneButtonTapped
        case leaveCodesButtonTapped
        case leaveCodesCancelled
        case newRecoveryCodesButtonTapped
        case turnOffButtonTapped
        case passwordPromptCancelled
        case passwordPromptConfirmed
        case recoveryCodesResponse(Result<[String], FilesClientError>)
        case disableResponse(Result<Bool, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID {
        case load
        case action
        case qrCode
    }

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .task where state.isWorking || state.isShowingRecoveryCodes || state.isEnrolling:
                return .none

            case .task, .retryButtonTapped:
                state.phase = .loading
                state.errorMessage = nil
                return loadStatus(serverURL: state.serverURL)

            case let .statusResponse(.success(status)):
                state.errorMessage = nil
                state.passwordPrompt = status.isEnabled && state.isEnrolling
                    ? PasswordPrompt(action: .newRecoveryCodes)
                    : nil
                state.phase = status.isEnabled ? .on(recoveryCodesLeft: status.recoveryCodesLeft) : .off
                return .none

            case let .statusResponse(.failure(error)):
                state.phase = .failed(error.userMessage)
                return .none

            case .turnOnButtonTapped:
                guard state.phase == .off, !state.isWorking else { return .none }
                state.isWorking = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.setupResponse(apiResult { try await filesClient.beginTwoFactorSetup(serverURL) }))
                }
                .cancellable(id: CancelID.action, cancelInFlight: true)

            case let .setupResponse(.success(setup)):
                state.isWorking = false
                state.code = ""
                state.phase = .enrolling(setup)
                return .run { send in await send(.qrCodeRendered(Self.qrCodePNG(for: setup.uri))) }
                    .cancellable(id: CancelID.qrCode, cancelInFlight: true)

            case let .qrCodeRendered(png):
                state.qrCode.png = png
                return .none

            case let .setupResponse(.failure(error)):
                state.isWorking = false
                state.errorMessage = error.userMessage
                return .none

            case let .codeChanged(text):
                state.code = CredentialRules.authenticatorCode(text)
                guard state.code.count == CredentialRules.authenticatorCodeLength, !state.isWorking,
                      case .enrolling = state.phase
                else {
                    return .none
                }
                return .send(.confirmButtonTapped)

            case .confirmButtonTapped:
                guard case .enrolling = state.phase,
                      state.code.count == CredentialRules.authenticatorCodeLength,
                      !state.isWorking
                else {
                    return .none
                }
                state.isWorking = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let code = state.code
                let filesClient = filesClient
                return .run { send in
                    try await send(.confirmResponse(apiResult { try await filesClient.confirmTwoFactorSetup(
                        serverURL,
                        code
                    ) }))
                }
                .cancellable(id: CancelID.action, cancelInFlight: true)

            case let .confirmResponse(.success(codes)):
                state.isWorking = false
                state.code = ""
                state.phase = .showingRecoveryCodes(codes)
                return .cancel(id: CancelID.load)

            case let .confirmResponse(.failure(error)):
                state.isWorking = false
                state.errorMessage = error.userMessage
                // Six boxes of a wrong code would have to be erased one by one. A refusal clears
                // them; a dropped connection keeps what was typed.
                if case .serverMessage(401, _) = error {
                    state.code = ""
                }
                return settle(after: error, isEnabled: true, serverURL: state.serverURL)

            case .qrCodeToggled:
                state.qrCode.display = state.qrCode.display.toggled
                return .none

            case .cancelSetupButtonTapped:
                guard !state.isWorking else { return .none }
                state.phase = .off
                state.code = ""
                state.errorMessage = nil
                return .cancel(id: CancelID.qrCode)

            case .leaveCodesButtonTapped:
                guard state.isShowingRecoveryCodes else { return .none }
                state.leavingCodes = .asking
                return .none

            case .leaveCodesCancelled:
                state.leavingCodes = .notAsked
                return .none

            case .recoveryCodesDoneButtonTapped:
                state.leavingCodes = .notAsked
                guard case let .showingRecoveryCodes(codes) = state.phase else { return .none }
                state.phase = .on(recoveryCodesLeft: codes.count)
                return .none

            case .newRecoveryCodesButtonTapped:
                guard case .on = state.phase, !state.isWorking else { return .none }
                state.errorMessage = nil
                state.passwordPrompt = PasswordPrompt(action: .newRecoveryCodes)
                return .none

            case .turnOffButtonTapped:
                guard case .on = state.phase, !state.isWorking else { return .none }
                state.errorMessage = nil
                state.passwordPrompt = PasswordPrompt(action: .turnOff)
                return .none

            case .passwordPromptCancelled:
                guard !state.isWorking else { return .none }
                state.passwordPrompt = nil
                state.errorMessage = nil
                return .none

            case .passwordPromptConfirmed:
                guard let prompt = state.passwordPrompt, state.isPasswordPromptConfirmEnabled else { return .none }
                state.isWorking = true
                state.errorMessage = nil
                let serverURL = state.serverURL
                let password = prompt.password
                let filesClient = filesClient
                switch prompt.action {
                case .newRecoveryCodes:
                    return .run { send in
                        try await send(.recoveryCodesResponse(apiResult { try await filesClient.replaceRecoveryCodes(
                            serverURL,
                            password
                        ) }))
                    }
                    .cancellable(id: CancelID.action, cancelInFlight: true)
                case .turnOff:
                    return .run { send in
                        try await send(.disableResponse(apiResult {
                            try await filesClient.disableTwoFactor(serverURL, password)
                            return true
                        }))
                    }
                    .cancellable(id: CancelID.action, cancelInFlight: true)
                }

            case let .recoveryCodesResponse(.success(codes)):
                state.isWorking = false
                state.passwordPrompt = nil
                state.phase = .showingRecoveryCodes(codes)
                return .none

            case let .recoveryCodesResponse(.failure(error)):
                state.isWorking = false
                state.errorMessage = error.userMessage
                return .none

            case .disableResponse(.success):
                state.isWorking = false
                state.passwordPrompt = nil
                state.phase = .off
                return .none

            case let .disableResponse(.failure(error)):
                state.isWorking = false
                state.errorMessage = error.userMessage
                return settle(after: error, isEnabled: false, serverURL: state.serverURL)
            }
        }
    }

    private func settle(after error: FilesClientError, isEnabled: Bool, serverURL: URL) -> Effect<Action> {
        guard error.loadFailure == .unreachable else { return .none }
        let filesClient = filesClient
        return .run { send in
            guard let status = try? await filesClient.fetchTwoFactorStatus(serverURL),
                  status.isEnabled == isEnabled else { return }
            await send(.statusResponse(.success(status)))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    private func loadStatus(serverURL: URL) -> Effect<Action> {
        let filesClient = filesClient
        return .run { send in
            try await send(.statusResponse(apiResult { try await filesClient.fetchTwoFactorStatus(serverURL) }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }
}
