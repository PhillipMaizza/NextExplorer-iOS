import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import SwiftUI

/// Admin only user management, reachable from Settings for a signed in admin. Mirrors the web
/// client's `AdminUsers` / `UserList` / `UserDetail` screens: a list of every user, then a
/// detail screen with Profile, Security and (with the `USER_VOLUMES` feature) Volumes tabs.
///
/// Backed by the admin endpoints under `/api/users`, verified against
/// `backend/src/routes/users.js` and `backend/src/routes/userVolumes.js`. The server rejects
/// demoting an admin (a `PATCH` dropping `admin` always 400s), so this screen only grants.
@Reducer
public struct UserManagementFeature {
    enum CancelID: Hashable {
        /// User list and feature flag load. A new load supersedes any in flight one.
        case load
        case reload
        /// Per user volume loads, so switching users mid fetch can't land stale volumes.
        case volumes
        /// Profile save for the open detail user. Its own id so it can't silently cancel a
        /// concurrent grant or delete, and vice versa; all three are cancelled with the detail.
        case saveProfile
        /// Grant admin for the open detail user, cancelled with the detail.
        case grantRole
        /// Delete for the open detail user, cancelled with the detail.
        case deleteUser
        /// Unlock, two factor reset or passkey reset for the open detail user, cancelled with the detail.
        case securityReset
        /// Volume assign and update for the open detail user, cancelled with the detail. Separate
        /// from `volumeRemoval` so removing a volume can't cancel a save whose sheet is spinning.
        case volumeSave
        /// Removal of one volume, cancelled with the detail. Per volume so confirming the same one twice
        /// runs a single DELETE (the second would 404) while two different volumes both complete.
        case volumeRemoval(String)
        case createUser
        case setPassword
    }

    public struct CreateUserState: Equatable, Sendable {
        public var email = ""
        public var username = ""
        public var password = ""
        public var isAdmin = false
        public var isSubmitting = false
        public var errorMessage: String?
        var takenUsernames: Set<String> = []
        var passwordEmails: Set<String> = []

        /// Inline field errors, shown only once the user has typed something. An empty field
        /// is "not yet filled in", not "wrong".
        var emailError: String? {
            if email.trimmed.isEmpty {
                return nil
            }
            guard CredentialRules.isEmailShaped(email) else { return L10n.UserManagement.errorEmailInvalid }
            return passwordEmails.contains(CredentialRules.emailKey(email)) ? L10n.UserManagement.errorEmailTaken : nil
        }

        var passwordError: String? {
            password.isEmpty || CredentialRules.isPasswordLongEnough(password)
                ? nil
                : L10n.UserManagement.errorPasswordTooShort(CredentialRules.minimumPasswordLength)
        }

        var usernameError: String? {
            takenUsernames.contains(CredentialRules.usernameKey(username))
                ? L10n.UserManagement.errorUsernameTaken
                : nil
        }

        var isSubmitEnabled: Bool {
            CredentialRules.isEmailShaped(email)
                && CredentialRules.isPasswordLongEnough(password)
                && emailError == nil
                && usernameError == nil
                && !isSubmitting
        }
    }

    public struct PasswordSheetState: Equatable, Sendable {
        public var userID: String
        public var userLabel: String
        public let hasExistingPassword: Bool
        public var password = ""
        public var isSubmitting = false
        public var errorMessage: String?

        var passwordError: String? {
            password.isEmpty || CredentialRules.isPasswordLongEnough(password)
                ? nil
                : L10n.UserManagement.errorPasswordTooShort(CredentialRules.minimumPasswordLength)
        }

        var isSubmitEnabled: Bool {
            CredentialRules.isPasswordLongEnough(password) && !isSubmitting
        }
    }

    /// Local state for the Assign or Edit Volume sheet. `editingVolumeID == nil` means add.
    public struct VolumeSheetState: Equatable, Sendable {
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

    public enum Operation: Sendable {
        case savingProfile, updatingRoles, resettingSecurity
    }

    @ObservableState
    public struct State: Equatable {
        public let serverURL: URL
        public let currentUserID: String

        public var users: IdentifiedArrayOf<User> = []
        public var phase: DataPhase = .idle
        public var searchQuery = ""
        public var sortOption: SortOption = .type
        public var sortDirection: BrowseFeature.SortDirection = .ascending
        public var sortSheet: SortSheetPhase = .hidden
        /// `GET /api/features`, loaded once it has answered. The flag load is best effort and
        /// shouldn't block the user list, so a failed one is retried once when a detail screen opens.
        public var isUserVolumesEnabled: Bool?

        public var detailUserID: User.ID?
        public var detailTab: DetailTab = .profile
        public var detailErrorMessage: String?

        /// Independent writes that can overlap.
        public var running: Set<Operation> = []

        // Profile form, seeded from the selected user each time detail opens.
        public var editDisplayName = ""
        public var editUsername = ""
        public var editEmail = ""
        public var isSavingProfile: Bool {
            running.contains(.savingProfile)
        }

        public var isUpdatingRoles: Bool {
            running.contains(.updatingRoles)
        }

        /// Pending two factor or passkey reset confirmation for the detail user. Both drop a
        /// sign in protection, so they ask first; releasing a lock does not.
        public var securityResetToConfirm: UserSecurityReset?
        public var isResettingSecurity: Bool {
            running.contains(.resettingSecurity)
        }

        /// Whether the two factor or passkey confirmation is on screen; a lock release never asks.
        var isConfirmingSecurityReset: Bool {
            securityResetToConfirm?.confirmTitle != nil
        }

        public var volumes: IdentifiedArrayOf<UserVolume> = []
        /// The current detail user's volumes load. `.loaded` stops a user with genuinely zero
        /// volumes from hitting the endpoint again on every tab switch.
        public var volumesPhase: DataPhase = .idle
        public var volumeToRemove: UserVolume?
        /// Volumes whose DELETE is in flight. A second confirm for one of them is ignored: cancelling
        /// the first request only stops listening for it, so the server could apply it and then 404 the
        /// second.
        public var removingVolumeIDs: Set<String> = []

        public var userToDelete: User?
        /// Pending "Grant Admin" confirmation. The server refuses to demote an admin, so the
        /// grant is irreversible from the app and always asks first.
        public var userToGrantAdmin: User?
        public var createSheet: CreateUserState?
        public var passwordSheet: PasswordSheetState?
        public var volumeSheet: VolumeSheetState?

        /// Set by a successful mutation; the view turns it into a toast, then clears it.
        public var toast: String?

        public init(serverURL: URL, currentUserID: String) {
            self.serverURL = serverURL
            self.currentUserID = currentUserID
        }

        public var detailUser: User? {
            detailUserID.flatMap { users[id: $0] }
        }

        public var isViewingOwnAccount: Bool {
            detailUserID == currentUserID
        }

        /// Substring filter on display name, username and email, then sorted per the sort
        /// sheet. `.type` puts admins first, then by name; the direction flips the whole list.
        public var displayedUsers: [User] {
            let query = searchQuery.trimmed.lowercased()
            let base = query.isEmpty
                ? Array(users)
                : users.filter { user in
                    let haystack = [user.displayName, user.username, user.email]
                        .compactMap { $0?.lowercased() }
                        .joined(separator: " ")
                    return haystack.contains(query)
                }
            let sorted = base.sorted { lhs, rhs in
                switch sortOption {
                case .type where lhs.isAdmin != rhs.isAdmin:
                    return lhs.isAdmin && !rhs.isAdmin
                case .email:
                    let cmp = (lhs.email ?? "").localizedCaseInsensitiveCompare(rhs.email ?? "")
                    return cmp == .orderedSame ? lhs.id < rhs.id : cmp == .orderedAscending
                case .type, .name:
                    let cmp = lhs.displayLabel.localizedCaseInsensitiveCompare(rhs.displayLabel)
                    return cmp == .orderedSame ? lhs.id < rhs.id : cmp == .orderedAscending
                }
            }
            return sortDirection == .ascending ? sorted : sorted.reversed()
        }

        public var isSearchWithoutResults: Bool {
            !searchQuery.trimmed.isEmpty && !users.isEmpty && displayedUsers.isEmpty
        }

        public var isProfileDirty: Bool {
            guard let user = detailUser else { return false }
            return editDisplayName != (user.displayName ?? "")
                || editUsername != user.username
                || editEmail != (user.email ?? "")
        }

        /// Inline error for the Profile email field. The server requires a non empty email and
        /// 409s on a duplicate; the shape check is a client side nicety.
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

        /// The server stores a blank username as `null`, which can't decode back, so the form
        /// refuses to submit an empty one.
        public var profileUsernameError: String? {
            if editUsername.trimmed.isEmpty {
                return L10n.UserManagement.errorUsernameRequired
            }
            let key = CredentialRules.usernameKey(editUsername)
            return otherUsers.contains { CredentialRules.usernameKey($0.username) == key }
                ? L10n.UserManagement.errorUsernameTaken
                : nil
        }

        private var otherUsers: [User] {
            users.filter { $0.id != detailUserID }
        }

        public var isProfileSaveEnabled: Bool {
            isProfileDirty && !isSavingProfile && profileEmailError == nil && profileUsernameError == nil
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case refreshRequested
        case usersResponse(Result<[User], FilesClientError>)
        case featuresResponse(ServerFeatures)
        case searchQueryChanged(String)
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(BrowseFeature.SortDirection)
        case sortSheetTapped
        case sortSheetDismissed

        case userTapped(User.ID)
        case detailDismissed
        case detailTabChanged(DetailTab)
        case volumesResponse(Result<[UserVolume], FilesClientError>)

        case editDisplayNameChanged(String)
        case editUsernameChanged(String)
        case editEmailChanged(String)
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

        case createUserTapped
        case createSheetDismissed
        case createEmailChanged(String)
        case createUsernameChanged(String)
        case createPasswordChanged(String)
        case createIsAdminChanged(Bool)
        case createSubmitTapped
        case createResponse(Result<User, FilesClientError>)

        case setPasswordTapped
        case passwordSheetDismissed
        case passwordFieldChanged(String)
        case passwordSubmitTapped
        case passwordResponse(Result<Bool, FilesClientError>)

        case addVolumeTapped
        case editVolumeTapped(UserVolume)
        case volumeSheetDismissed
        case volumeBrowseRequested(String?)
        case volumeBrowseLoaded(AdminDirectoryListing)
        case volumeBrowseFailed(String)
        case volumeLabelChanged(String)
        case volumePathSelected(String)
        case volumeAccessModeChanged(ShareAccessMode)
        case volumeSubmitTapped
        case volumeResponse(Result<UserVolume, FilesClientError>)
        case removeVolumeTapped(UserVolume)
        case removeVolumeConfirmed
        case removeVolumeCancelled
        case removeVolumeResponse(UserVolume, Result<Bool, FilesClientError>)

        case toastDismissed
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceUsers)
    }
}
