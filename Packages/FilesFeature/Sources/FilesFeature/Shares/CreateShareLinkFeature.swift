import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

/// Drives the "Create Share Link" sheet (`CreateShareLinkSheet`): mirrors the web client's
/// `ShareDialog.vue`. Two screens in one state: the form, then the created link confirmation
/// (`step` is `.created`).
@Reducer
public struct CreateShareLinkFeature {
    /// Days ahead the expiration date defaults to when the user first enables it.
    static let defaultExpiryDays: Double = 7

    /// The sheet's progress: the form being filled in, the link being made, then the made link.
    public enum Step: Equatable, Sendable {
        case form
        case creating
        case created(CreatedShare)
    }

    public enum CopiedField: Equatable, Sendable {
        case shareLink
        case directLink
    }

    static let copyFeedbackSeconds: Double = 2

    @ObservableState
    public struct State: Equatable {
        public var serverURL: URL
        public var itemName: String
        public var itemPath: String
        public var isDirectory: Bool
        public var isWritable: Bool
        var shouldCheckWritability: Bool

        public var label: String
        public var accessChoice: ShareAccessChoice = .canDownload
        public var permissions = SharePermissions.defaults(for: .anyone)
        public var target: ShareTarget = .anyone
        public var isPasswordEnabled = false
        public var password = ""
        public var isExpiryEnabled = false
        public var expiresAt: Date
        /// Set once the user changes the expiry toggle or date, so a late arriving
        /// preferences fetch doesn't stomp on their choice.
        var hasTouchedExpiry = false

        public var step: Step = .form
        /// What the form says went wrong: a field left inconsistent, the user list failing to
        /// load, or the server refusing the link. Several sources, so it lives beside `step`.
        public var errorMessage: String?
        public var directLinkMode: DirectLinkMode = .auto
        public var copied: CopiedField?

        /// Shareable users list, loaded the first time "Specific users" is chosen.
        public var shareableUsers: IdentifiedArrayOf<User> = []
        public var selectedUserIDs: Set<User.ID> = []
        public var usersPhase: DataPhase = .idle
        /// Shared with `SharedFeature`: bumping it makes the Shared tab reload.
        @Shared(.inMemory(SharedFeature.revisionKey)) var shareLinksRevision = 0

        public var accessMode: ShareAccessMode {
            accessChoice.accessMode
        }

        public init(
            serverURL: URL,
            itemName: String,
            itemPath: String,
            isDirectory: Bool,
            isWritable: Bool = true,
            shouldCheckWritability: Bool = false,
            now: Date
        ) {
            self.serverURL = serverURL
            self.itemName = itemName
            self.itemPath = itemPath
            self.isDirectory = isDirectory
            self.isWritable = isWritable
            self.shouldCheckWritability = shouldCheckWritability
            label = itemName
            expiresAt = now.addingTimeInterval(defaultExpiryDays * 24 * 60 * 60)
        }

        /// Full logical path of the shared item: parent path plus name, matching the
        /// server's `sourcePath` expectation.
        public var sourcePath: String {
            itemPath.isEmpty ? itemName : "\(itemPath)/\(itemName)"
        }

        public var isCreating: Bool {
            step == .creating
        }

        public var createdShare: CreatedShare? {
            if case let .created(share) = step {
                return share
            }
            return nil
        }

        /// Only the form makes a link: never a second one while the first is on its way or made.
        public var isCreateEnabled: Bool {
            guard step == .form else { return false }
            if target == .users {
                return !selectedUserIDs.isEmpty
            }
            return true
        }

        public var shareLink: URL? {
            createdShare.flatMap { URL(string: $0.share.shareLink(serverURL: serverURL)) }
        }

        public var directLink: URL? {
            createdShare.flatMap { URL(string: $0.share.directLink(serverURL: serverURL, mode: directLinkMode)) }
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case preferencesResponse(UserPreferences)
        case writabilityResponse(Bool)
        case labelChanged(String)
        case accessChoiceChanged(ShareAccessChoice)
        case permissionsChanged(SharePermissions)
        case targetChanged(ShareTarget)
        case passwordEnabledChanged(Bool)
        case passwordChanged(String)
        case expiryEnabledChanged(Bool)
        case expiresAtChanged(Date)
        case directLinkModeChanged(DirectLinkMode)
        case userToggled(User.ID)
        case shareableUsersResponse(Result<[User], FilesClientError>)
        case copyTapped(CopiedField)
        case copyFeedbackExpired
        case createTapped
        case createResponse(Result<CreatedShare, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.date) var date
    @Dependency(\.calendar) var calendar
    @Dependency(\.continuousClock) var clock

    private enum CancelID { case copyFeedback }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                let serverURL = state.serverURL
                let filesClient = filesClient
                let shouldCheckWritability = state.shouldCheckWritability
                let isDirectory = state.isDirectory
                let folder = state.itemPath
                let name = state.itemName
                let source = state.sourcePath
                return .run { send in
                    if let preferences = try? await filesClient.fetchPreferences(serverURL) {
                        await send(.preferencesResponse(preferences))
                    }
                    guard shouldCheckWritability else { return }
                    if isDirectory {
                        guard let listing = try? await filesClient.browse(serverURL, source) else { return }
                        await send(.writabilityResponse(listing.access.canWrite))
                    } else {
                        guard let listing = try? await filesClient.browse(serverURL, folder) else { return }
                        let item = listing.items.first { $0.name == name }
                        await send(.writabilityResponse(listing.access.canWrite && item?.readOnly == nil))
                    }
                }

            case let .writabilityResponse(isWritable):
                state.isWritable = isWritable
                if !isWritable, state.accessChoice.accessMode == .readwrite {
                    state.permissions = ShareAccessChoice.canDownload.applied(
                        to: state.permissions,
                        from: state.accessChoice
                    )
                    state.accessChoice = .canDownload
                }
                return .none

            case let .preferencesResponse(preferences):
                // Match the web client: a user with a default expiration set gets expiry
                // switched on and pre dated when the sheet opens. Skipped once the user has
                // already touched the expiry controls.
                guard !state.hasTouchedExpiry,
                      let expiration = preferences.defaultShareExpiration,
                      let expiresAt = expiration.expirationDate(from: date.now, calendar: calendar)
                else { return .none }
                state.isExpiryEnabled = true
                state.expiresAt = expiresAt
                return .none

            case let .labelChanged(label):
                state.label = label
                return .none

            case let .accessChoiceChanged(choice):
                state.permissions = choice.applied(to: state.permissions, from: state.accessChoice)
                state.accessChoice = choice
                state.errorMessage = nil
                return .none

            case let .permissionsChanged(permissions):
                state.permissions = permissions
                return .none

            case let .targetChanged(target):
                state.target = target
                state.permissions.showsVersions = target == .users
                state.permissions.canDownloadVersions = target == .users
                state.errorMessage = nil
                guard target == .users, state.usersPhase.shouldLoadOnAppear else { return .none }
                state.usersPhase = .loading
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.shareableUsersResponse(apiResult {
                        try await filesClient.shareableUsers(serverURL)
                    }))
                }

            case let .shareableUsersResponse(.success(users)):
                state.usersPhase = .loaded
                state.shareableUsers = IdentifiedArray(users, id: \.id, uniquingIDsWith: { first, _ in first })
                return .none

            case let .shareableUsersResponse(.failure(error)):
                state.usersPhase = .failed(error.userMessage)
                return .none

            case let .userToggled(id):
                if state.selectedUserIDs.contains(id) {
                    state.selectedUserIDs.remove(id)
                } else {
                    state.selectedUserIDs.insert(id)
                }
                return .none

            case let .passwordEnabledChanged(isEnabled):
                state.isPasswordEnabled = isEnabled
                state.errorMessage = nil
                return .none

            case let .passwordChanged(password):
                state.password = password
                state.errorMessage = nil
                return .none

            case let .expiryEnabledChanged(isEnabled):
                state.isExpiryEnabled = isEnabled
                state.hasTouchedExpiry = true
                state.errorMessage = nil
                return .none

            case let .expiresAtChanged(date):
                state.expiresAt = date
                state.hasTouchedExpiry = true
                state.errorMessage = nil
                return .none

            case let .directLinkModeChanged(mode):
                state.directLinkMode = mode
                return .none

            case let .copyTapped(field):
                state.copied = field
                let clock = clock
                return .run { send in
                    try await clock.sleep(for: .seconds(Self.copyFeedbackSeconds))
                    await send(.copyFeedbackExpired, animation: DSMotion.quickFade)
                }
                .cancellable(id: CancelID.copyFeedback, cancelInFlight: true)

            case .copyFeedbackExpired:
                state.copied = nil
                return .none

            case .createTapped:
                guard state.isCreateEnabled else { return .none }
                // Turning protection on but leaving the field blank would otherwise send no
                // password and quietly create an unprotected share, the opposite of intent.
                if state.isPasswordEnabled, state.password.isEmpty {
                    state.errorMessage = L10n.CreateShare.errorPasswordRequired
                    return .none
                }
                if state.isExpiryEnabled, state.expiresAt <= date.now {
                    state.errorMessage = L10n.CreateShare.errorPastExpiration
                    return .none
                }
                state.step = .creating
                state.errorMessage = nil
                let request = CreateShareLinkRequest(
                    sourcePath: state.sourcePath,
                    label: state.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? nil
                        : state.label.trimmingCharacters(in: .whitespacesAndNewlines),
                    accessMode: state.accessMode,
                    target: state.target,
                    password: state.target == .anyone && state.isPasswordEnabled && !state.password.isEmpty
                        ? state.password
                        : nil,
                    userIds: state.target == .users ? Array(state.selectedUserIDs) : [],
                    expiresAt: state.isExpiryEnabled ? state.expiresAt : nil,
                    permissions: state.permissions
                )
                let serverURL = state.serverURL
                let filesClient = filesClient
                return .run { send in
                    try await send(.createResponse(apiResult {
                        try await filesClient.createShareLink(serverURL, request)
                    }), animation: DSMotion.listDiff)
                }

            case let .createResponse(.success(created)):
                state.step = .created(created)
                state.$shareLinksRevision.withLock { $0 += 1 }
                return .none

            case let .createResponse(.failure(error)):
                state.step = .form
                state.errorMessage = error.userMessage
                return .none
            }
        }
    }
}
