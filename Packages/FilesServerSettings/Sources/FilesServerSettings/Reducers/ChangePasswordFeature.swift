import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NetworkClient

/// The signed in user changing their own local password via `POST /api/auth/password`,
/// mirroring the web client's `SettingsPassword.vue`. Reached from a row next to Sign Out.
///
/// An account that only ever signed in through single sign on has no password to change, so the
/// same screen runs in `.add` mode: no current password, `POST /api/auth/password/add`.
///
/// No profile editing here: the backend has no self service profile endpoint
/// (`PATCH /api/users/:id` is admin only), so display name changes go through User Management.
@Reducer
public struct ChangePasswordFeature {
    /// Semantic field errors; the view maps them to `L10n`.
    enum NewPasswordError: Equatable, Sendable {
        case tooShort(minimum: Int)
    }

    enum ConfirmPasswordError: Equatable, Sendable {
        case mismatch
    }

    public enum Mode: Equatable, Sendable {
        case change
        case add

        var succeeded: Action.Delegate {
            switch self {
            case .change: .passwordChanged
            case .add: .passwordAdded
            }
        }
    }

    /// Where the form is: being filled in, sent, confirmed, or refused with the server's reason.
    /// A refusal stays on screen while the user corrects the fields; a confirmation goes away
    /// as soon as they type again.
    enum Phase: Equatable, Sendable {
        case editing
        case submitting
        case succeeded
        case failed(String)
        case wrongCurrentPassword

        var currentPasswordError: String? {
            switch self {
            case .wrongCurrentPassword: L10n.ChangePassword.wrongCurrent
            case .editing, .submitting, .succeeded, .failed: nil
            }
        }
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        let mode: Mode
        var currentPassword = ""
        var newPassword = ""
        var confirmPassword = ""
        var phase: Phase = .editing

        public init(serverURL: URL, mode: Mode = .change) {
            self.serverURL = serverURL
            self.mode = mode
        }

        var isSubmitting: Bool {
            phase == .submitting
        }

        var errorMessage: String? {
            if case let .failed(message) = phase {
                return message
            }
            return nil
        }

        var isDirty: Bool {
            [currentPassword, newPassword, confirmPassword].contains { !$0.isEmpty }
        }

        var currentPasswordError: String? {
            phase.currentPasswordError
        }

        /// Shown once the field has content. An empty field is "not filled in yet", not wrong.
        var newPasswordError: NewPasswordError? {
            newPassword.isEmpty || CredentialRules.isPasswordLongEnough(newPassword)
                ? nil
                : .tooShort(minimum: CredentialRules.minimumPasswordLength)
        }

        var confirmError: ConfirmPasswordError? {
            confirmPassword.isEmpty || confirmPassword == newPassword ? nil : .mismatch
        }

        var isSubmitEnabled: Bool {
            (mode == .add || !currentPassword.isEmpty)
                && CredentialRules.isPasswordLongEnough(newPassword)
                && newPassword == confirmPassword
                && !isSubmitting
        }
    }

    public enum Action: Equatable, Sendable {
        case currentPasswordChanged(String)
        case newPasswordChanged(String)
        case confirmPasswordChanged(String)
        case submitButtonTapped
        case response(Result<Bool, FilesClientError>)
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            /// The account now has a password, so the Settings row stops offering to add one.
            case passwordAdded
            case passwordChanged
        }
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case submit }

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .currentPasswordChanged(value):
                state.currentPassword = value
                state.dismissSuccess()
                return .none

            case let .newPasswordChanged(value):
                state.newPassword = value
                state.dismissSuccess()
                return .none

            case let .confirmPasswordChanged(value):
                state.confirmPassword = value
                state.dismissSuccess()
                return .none

            case .submitButtonTapped:
                guard state.isSubmitEnabled else { return .none }
                state.phase = .submitting
                let serverURL = state.serverURL
                let current = state.currentPassword
                let new = state.newPassword
                let mode = state.mode
                let filesClient = filesClient
                return .run { send in
                    try await send(.response(apiResult {
                        switch mode {
                        case .change: try await filesClient.changeOwnPassword(serverURL, current, new)
                        case .add: try await filesClient.addOwnPassword(serverURL, new)
                        }
                        return true
                    }))
                }
                .cancellable(id: CancelID.submit, cancelInFlight: true)

            case .response(.success):
                state.currentPassword = ""
                state.newPassword = ""
                state.confirmPassword = ""
                state.phase = .succeeded
                return .send(.delegate(state.mode.succeeded))

            case let .response(.failure(error)):
                state.phase = state.mode == .change && error.statusCode == HTTPStatus.unauthorized.rawValue
                    ? .wrongCurrentPassword
                    : .failed(error.userMessage)
                return .none

            case .delegate:
                return .none
            }
        }
    }
}

private extension ChangePasswordFeature.State {
    /// Typing again takes down a confirmation, but leaves a refusal up while it is being fixed.
    mutating func dismissSuccess() {
        if phase == .succeeded {
            phase = .editing
        }
    }
}
