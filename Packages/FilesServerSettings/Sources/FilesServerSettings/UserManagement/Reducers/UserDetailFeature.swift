import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NXTFoundation

@Reducer
public struct UserDetailFeature {
    enum CancelID: Hashable {
        case saveProfile
        case grantRole
        case deleteUser(User.ID)
        case securityReset
    }

    enum Operation: Sendable {
        case savingProfile, updatingRoles, resettingSecurity, removingUser, removingVolume
    }

    struct Failure: Equatable, Sendable {
        let operation: Operation
        let message: String
        var subject: String?
    }

    public enum DetailTab: String, Hashable, Sendable, CaseIterable {
        case profile
        case security
        case volumes

        var title: String {
            switch self {
            case .profile: L10n.UserManagement.tabProfile
            case .security: L10n.UserManagement.tabSecurity
            case .volumes: L10n.UserManagement.tabVolumes
            }
        }
    }

    @CasePathable
    @dynamicMemberLookup
    enum Confirmation: Equatable {
        case delete(User)
        case grantAdmin(User)
        case securityReset(UserSecurityReset)
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        var isOwnAccount: Bool
        var user: User
        var otherUsers: [User]
        var tab: DetailTab = .profile
        var failure: Failure?

        var running: Set<Operation> = []

        var editDisplayName = ""
        var editUsername = ""
        var editEmail = ""

        var confirmation: Confirmation?

        var volumes: UserVolumesFeature.State

        init(
            serverURL: URL,
            user: User,
            otherUsers: [User],
            isOwnAccount: Bool
        ) {
            self.serverURL = serverURL
            self.user = user
            self.otherUsers = otherUsers
            self.isOwnAccount = isOwnAccount
            volumes = UserVolumesFeature.State(serverURL: serverURL, userID: user.id)
            seedProfileForm()
        }

        func failure(of operation: Operation) -> Failure? {
            failure?.operation == operation ? failure : nil
        }

        func title(for failure: Failure) -> String {
            switch failure.operation {
            case .savingProfile: L10n.Common.saveFailedTitle
            case .updatingRoles: L10n.UserDetail.failedGrantAdmin(user.displayLabel)
            case .resettingSecurity: L10n.UserDetail.failedRecovery
            case .removingUser: L10n.UserDetail.failedRemoveUser(failure.subject ?? user.displayLabel)
            case .removingVolume: L10n.UserDetail.failedVolume
            }
        }

        var isSavingProfile: Bool {
            running.contains(.savingProfile)
        }

        var isUpdatingRoles: Bool {
            running.contains(.updatingRoles)
        }

        var isRemovingUser: Bool {
            running.contains(.removingUser)
        }

        var isResettingSecurity: Bool {
            running.contains(.resettingSecurity)
        }

        var isConfirmingSecurityReset: Bool {
            confirmation?.securityReset?.confirmTitle != nil
        }

        public var isProfileDirty: Bool {
            editDisplayName != (user.displayName ?? "")
                || editUsername != user.username
                || editEmail != (user.email ?? "")
        }

        var profileEmailError: String? {
            if editEmail.trimmed.isEmpty {
                return L10n.UserManagement.errorEmailRequired
            }
            guard CredentialRules.isEmailShaped(editEmail) else { return L10n.UserManagement.errorEmailInvalid }
            let key = CredentialRules.emailKey(editEmail)
            return otherUsers.contains { $0.email.map(CredentialRules.emailKey) == key }
                ? L10n.UserManagement.errorEmailTaken
                : nil
        }

        var profileUsernameError: String? {
            if editUsername.trimmed.isEmpty {
                return L10n.UserManagement.errorUsernameRequired
            }
            let key = CredentialRules.usernameKey(editUsername)
            return otherUsers.contains { CredentialRules.usernameKey($0.username) == key }
                ? L10n.UserManagement.errorUsernameTaken
                : nil
        }

        var isProfileSaveEnabled: Bool {
            isProfileDirty && !isSavingProfile && profileEmailError == nil && profileUsernameError == nil
        }

        mutating func adopt(_ newUser: User) {
            if editDisplayName == user.displayName ?? "" {
                editDisplayName = newUser.displayName ?? ""
            }
            if editUsername == user.username {
                editUsername = newUser.username
            }
            if editEmail == user.email ?? "" {
                editEmail = newUser.email ?? ""
            }
            user = newUser
        }

        mutating func seedProfileForm(from user: User? = nil) {
            let user = user ?? self.user
            editDisplayName = user.displayName ?? ""
            editUsername = user.username
            editEmail = user.email ?? ""
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case delegate(Delegate)
        case tabChanged(DetailTab)
        case reopened
        case switchedTo(User, otherUsers: [User], isOwnAccount: Bool)
        case listAnswered(User, otherUsers: [User])
        case volumes(UserVolumesFeature.Action)

        case saveProfileButtonTapped
        case discardProfileButtonTapped
        case failureDismissed
        case profileResponse(Result<User, FilesClientError>)

        case grantAdminButtonTapped
        case grantAdminCancelled
        case grantAdminConfirmed
        case rolesResponse(Result<User, FilesClientError>)

        case securityResetButtonTapped(UserSecurityReset)
        case securityResetConfirmed
        case securityResetCancelled
        case securityResetResponse(User.ID, UserSecurityReset, Result<Bool, FilesClientError>)

        case deleteUserButtonTapped(User)
        case deleteUserConfirmed
        case deleteUserCancelled
        case deleteUserResponse(User.ID, Result<Bool, FilesClientError>)

        case setPasswordButtonTapped

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case updated(User)
            case deleted(User.ID)
            case toast(String)
            case setPasswordRequested(User)
        }
    }

    @Dependency(\.filesClient) var filesClient

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Scope(state: \.volumes, action: \.volumes) {
            UserVolumesFeature()
        }
        Reduce(reduceTabs)
        Reduce(reduceProfile)
        Reduce(reduceRoles)
        Reduce(reduceSecurity)
        Reduce(reduceDelete)
        Reduce(reduceVolumesDelegate)
        Reduce(reduceFailure)
    }
}
