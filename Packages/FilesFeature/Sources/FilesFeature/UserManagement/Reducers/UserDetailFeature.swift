import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization

@Reducer
public struct UserDetailFeature {
    enum CancelID: Hashable {
        case saveProfile
        case grantRole
        case deleteUser
        case securityReset
        case volumes
        case volumeSave
        case volumeRemoval(String)
    }

    public enum Operation: Sendable {
        case savingProfile, updatingRoles, resettingSecurity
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

    @ObservableState
    public struct State: Equatable, Identifiable {
        public var id: User.ID {
            user.id
        }

        public let serverURL: URL
        public let isOwnAccount: Bool
        public internal(set) var user: User
        var otherUsers: [User]
        public var isUserVolumesEnabled: Bool?

        public var tab: DetailTab = .profile
        public var errorMessage: String?

        public var running: Set<Operation> = []

        public var editDisplayName = ""
        public var editUsername = ""
        public var editEmail = ""

        public var securityResetToConfirm: UserSecurityReset?
        public var userToDelete: User?
        public var userToGrantAdmin: User?

        public var volumes: IdentifiedArrayOf<UserVolume> = []
        public var volumesPhase: DataPhase = .idle
        public var volumeToRemove: UserVolume?
        public var removingVolumeIDs: Set<String> = []
        public var volumeSheet: VolumeSheetState?

        public init(
            serverURL: URL,
            user: User,
            otherUsers: [User],
            isOwnAccount: Bool,
            isUserVolumesEnabled: Bool?
        ) {
            self.serverURL = serverURL
            self.user = user
            self.otherUsers = otherUsers
            self.isOwnAccount = isOwnAccount
            self.isUserVolumesEnabled = isUserVolumesEnabled
            seedProfileForm()
        }

        public var isSavingProfile: Bool {
            running.contains(.savingProfile)
        }

        public var isUpdatingRoles: Bool {
            running.contains(.updatingRoles)
        }

        public var isResettingSecurity: Bool {
            running.contains(.resettingSecurity)
        }

        var isConfirmingSecurityReset: Bool {
            securityResetToConfirm?.confirmTitle != nil
        }

        public var isProfileDirty: Bool {
            editDisplayName != (user.displayName ?? "")
                || editUsername != user.username
                || editEmail != (user.email ?? "")
        }

        public var profileEmailError: String? {
            if editEmail.trimmed.isEmpty {
                return L10n.UserManagement.errorEmailRequired
            }
            guard CredentialRules.isEmailShaped(editEmail) else { return L10n.UserManagement.errorEmailInvalid }
            let key = CredentialRules.emailKey(editEmail)
            return otherUsers.contains { $0.email.map(CredentialRules.emailKey) == key }
                ? L10n.UserManagement.errorEmailTaken
                : nil
        }

        public var profileUsernameError: String? {
            if editUsername.trimmed.isEmpty {
                return L10n.UserManagement.errorUsernameRequired
            }
            let key = CredentialRules.usernameKey(editUsername)
            return otherUsers.contains { CredentialRules.usernameKey($0.username) == key }
                ? L10n.UserManagement.errorUsernameTaken
                : nil
        }

        public var isProfileSaveEnabled: Bool {
            isProfileDirty && !isSavingProfile && profileEmailError == nil && profileUsernameError == nil
        }

        mutating func seedProfileForm(from user: User? = nil) {
            let user = user ?? self.user
            editDisplayName = user.displayName ?? ""
            editUsername = user.username
            editEmail = user.email ?? ""
        }

        mutating func reopen() {
            tab = .profile
            errorMessage = nil
            volumes = []
            volumesPhase = .idle
            seedProfileForm()
        }

        mutating func adopt(_ user: User, otherUsers: [User]) {
            self.user = user
            self.otherUsers = otherUsers
            if !isProfileDirty {
                seedProfileForm()
            }
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case delegate(Delegate)
        case tabChanged(DetailTab)
        case loadVolumes
        case volumesResponse(Result<[UserVolume], FilesClientError>)

        case saveProfileTapped
        case profileResponse(Result<User, FilesClientError>)

        case grantAdminTapped
        case grantAdminCancelled
        case grantAdminConfirmed
        case rolesResponse(Result<User, FilesClientError>)

        case securityResetTapped(UserSecurityReset)
        case securityResetConfirmed
        case securityResetCancelled
        case securityResetResponse(User.ID, UserSecurityReset, Result<Bool, FilesClientError>)

        case deleteUserTapped(User)
        case deleteUserConfirmed
        case deleteUserCancelled
        case deleteUserResponse(User.ID, Result<Bool, FilesClientError>)

        case setPasswordTapped

        case addVolumeTapped
        case editVolumeTapped(UserVolume)
        case volumeSheetDismissed
        case volumeBrowseRequested(String?)
        case volumeBrowseLoaded(AdminDirectoryListing)
        case volumeBrowseFailed(String)
        case volumePathSelected(String)
        case volumeSubmitTapped
        case volumeResponse(Result<UserVolume, FilesClientError>)
        case removeVolumeTapped(UserVolume)
        case removeVolumeConfirmed
        case removeVolumeCancelled
        case removeVolumeResponse(UserVolume, Result<Bool, FilesClientError>)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case updated(User)
            case deleted(User.ID)
            case toast(String)
            case setPasswordRequested(User)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(reduceTabs)
        Reduce(reduceProfile)
        Reduce(reduceRoles)
        Reduce(reduceSecurity)
        Reduce(reduceDelete)
        Reduce(reduceVolumeSheet)
        Reduce(reduceVolumeBrowse)
        Reduce(reduceVolumeSave)
        Reduce(reduceVolumeRemoval)
    }
}

public extension UserDetailFeature {
    struct VolumeSheetState: Equatable, Sendable {
        public var userID: String
        public var editingVolumeID: String?
        public var label = ""
        public var selectedPath = ""
        public var accessMode: ShareAccessMode = .readwrite
        public var isSubmitting = false
        public var errorMessage: String?
        public var browsePhase: DataPhase = .idle
        public var listing: AdminDirectoryListing?
        var otherVolumes: [UserVolume] = []

        var isEditing: Bool {
            editingVolumeID != nil
        }

        var isSubmitEnabled: Bool {
            !label.trimmed.isEmpty && !selectedPath.trimmed.isEmpty && !isSubmitting && labelError == nil
                && pathError == nil
        }

        var labelError: String? {
            if ReservedVolumeLabel.contains(label) {
                return L10n.UserDetail.volumeErrorReservedLabel(label.trimmed)
            }
            return otherVolumes.contains { $0.label == label.trimmed } ? L10n.UserDetail.volumeErrorLabelTaken : nil
        }

        var pathError: String? {
            guard !isEditing, !selectedPath.trimmed.isEmpty else { return nil }
            let path = URL(fileURLWithPath: selectedPath).standardizedFileURL.path
            return otherVolumes.contains { $0.path == path } ? L10n.UserDetail.volumeErrorPathTaken : nil
        }
    }
}
