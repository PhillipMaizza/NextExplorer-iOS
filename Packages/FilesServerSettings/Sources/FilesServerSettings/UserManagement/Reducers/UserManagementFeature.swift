import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import NXTFoundation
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
        case createUser
        case setPassword
    }

    struct CreateUserState: Equatable, Sendable {
        var email = ""
        var username = ""
        var password = ""
        var isAdmin = false
        var phase = DataPhase.idle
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

        var isDirty: Bool {
            !email.isEmpty || !username.isEmpty || !password.isEmpty || isAdmin
        }

        var request: CreateUserRequest {
            CreateUserRequest(
                email: email.trimmed,
                username: username.trimmed.isEmpty ? nil : username.trimmed,
                password: password,
                isAdmin: isAdmin
            )
        }

        var isSubmitting: Bool {
            phase == .loading
        }

        var errorMessage: String? {
            phase.errorMessage
        }

        var isSubmitEnabled: Bool {
            CredentialRules.isEmailShaped(email)
                && CredentialRules.isPasswordLongEnough(password)
                && emailError == nil
                && usernameError == nil
                && !isSubmitting
        }
    }

    struct PasswordSheetState: Equatable, Sendable {
        var userID: String
        var userLabel: String
        let hasExistingPassword: Bool
        var password = ""
        var phase = DataPhase.idle

        var passwordError: String? {
            password.isEmpty || CredentialRules.isPasswordLongEnough(password)
                ? nil
                : L10n.UserManagement.errorPasswordTooShort(CredentialRules.minimumPasswordLength)
        }

        var isSubmitting: Bool {
            phase == .loading
        }

        var errorMessage: String? {
            phase.errorMessage
        }

        var isSubmitEnabled: Bool {
            CredentialRules.isPasswordLongEnough(password) && !isSubmitting
        }
    }

    /// `.hidden` once a refresh no longer lists the open user: its requests keep running, but nothing shows it.
    public enum DetailVisibility: Sendable {
        case shown, hidden
    }

    enum UnsavedLeave: Equatable, Sendable {
        case asking(LeaveTarget)
        case saving(LeaveTarget)
    }

    enum LeaveTarget: Equatable, Sendable {
        case list
        case user(User.ID)
    }

    @ObservableState
    public struct State: Equatable {
        let serverURL: URL
        let currentUserID: String

        var users: IdentifiedArrayOf<User> = []
        var phase: DataPhase = .idle
        var searchQuery = ""
        var sortOption: SortOption = .type
        var sortDirection: SortDirection = .ascending
        /// `GET /api/features`, loaded once it has answered. The flag load is best effort and
        /// shouldn't block the user list, so a failed one is retried once when a detail screen opens.
        var isUserVolumesEnabled: Bool?

        @Presents public var detail: UserDetailFeature.State?
        var detailVisibility: DetailVisibility = .shown
        var detailUserID: User.ID? {
            detailVisibility == .shown ? detail?.user.id : nil
        }

        var leaving: UnsavedLeave?

        var isAskingToLeave: Bool {
            if case .asking = leaving { true } else { false }
        }

        var hasUnsavedProfile: Bool {
            detailUserID != nil && detail?.isProfileDirty == true && detail?.isSavingProfile == false
        }

        var createSheet: CreateUserState?
        var passwordSheet: PasswordSheetState?

        /// Set by a successful mutation; the view shows it and reports `toastDismissed`.
        public var toast: DSToastNotice?

        init(serverURL: URL, currentUserID: String) {
            self.serverURL = serverURL
            self.currentUserID = currentUserID
        }

        /// Substring filter on display name, username and email, then sorted per the sort
        /// sheet. `.type` puts admins first, then by name; the direction flips the whole list.
        var displayedUsers: [User] {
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
            return sortDirection.ordered(sorted)
        }

        public enum ListDisplay: Equatable, Sendable {
            case loading
            case failed(String)
            case empty
            case noMatches
            case users
        }

        public var listDisplay: ListDisplay {
            guard users.isEmpty else { return isSearchWithoutResults ? .noMatches : .users }
            return switch phase {
            case .idle, .loading: .loading
            case .loaded: .empty
            case let .failed(message, _): .failed(message)
            }
        }

        var refreshError: String? {
            users.isEmpty ? nil : phase.errorMessage
        }

        var isSearchWithoutResults: Bool {
            !searchQuery.trimmed.isEmpty && !users.isEmpty && displayedUsers.isEmpty
        }
    }

    public enum Action: BindableAction, Equatable, Sendable {
        case binding(BindingAction<State>)
        case onAppear
        case refreshRequested
        case usersResponse(Result<[User], FilesClientError>)
        case featuresResponse(ServerFeatures)
        case searchQueryChanged(String)
        case sortOptionChanged(SortOption)
        case sortDirectionChanged(SortDirection)

        case userButtonTapped(User.ID)
        case detailDismissed
        case detailBackButtonTapped
        case leaveSaveConfirmed
        case leaveDiscardConfirmed
        case leaveCancelled
        case detail(PresentationAction<UserDetailFeature.Action>)

        case createUserButtonTapped
        case createSheetDismissed
        case createSubmitButtonTapped
        case createResponse(Result<User, FilesClientError>)

        case passwordSheetDismissed
        case passwordSubmitButtonTapped
        case passwordResponse(Result<Bool, FilesClientError>)

        case toastDismissed
    }

    @Dependency(\.filesClient) var filesClient

    init() {}

    public var body: some ReducerOf<Self> {
        BindingReducer()
        Reduce(reduceUsers)
            .ifLet(\.$detail, action: \.detail) {
                UserDetailFeature()
            }
    }
}
