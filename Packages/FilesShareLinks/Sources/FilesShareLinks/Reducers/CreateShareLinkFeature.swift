import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization
import NXTFoundation

/// Drives the "Create Share Link" sheet (`CreateShareLinkSheet`): mirrors the web client's
/// `ShareDialog.vue`. Two screens in one state: the form, then the created link confirmation
/// (`step` is `.created`).
@Reducer
public struct CreateShareLinkFeature {
    /// Days ahead the expiration date defaults to when the user first enables it.
    static let defaultExpiryDays: Double = 7

    enum Step: Equatable, Sendable {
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
    public struct State: Equatable, ShareRecipientsState {
        var serverURL: URL
        public let itemName: String
        public let itemPath: String
        let isDirectory: Bool
        var isWritable: Bool
        var shouldCheckWritability: Bool

        var label: String
        var accessChoice: ShareAccessChoice = .canDownload
        var permissions = SharePermissions.defaults(for: .anyone)
        var target: ShareTarget = .anyone
        var isPasswordEnabled = false
        var password = ""
        var expiryPreset = EditShareFeature.ExpiryPreset.never
        var expiresAt: Date
        /// Set once the user changes the expiry toggle or date, so a late arriving
        /// preferences fetch doesn't stomp on their choice.
        var hasTouchedExpiry = false

        var step: Step = .form
        /// What the form says went wrong as a whole: the server refusing the link.
        var errorMessage: String?
        var fieldError: EditShareFeature.FieldError?
        var refusedSubmits = 0
        var directLinkMode: DirectLinkMode = .auto
        var copied: CopiedField?

        /// Shareable users list, loaded the first time "Specific users" is chosen.
        var shareableUsers: IdentifiedArrayOf<User> = []
        var selectedUserIDs: Set<User.ID> = []
        var usersPhase: DataPhase = .idle
        /// Shared with `SharedFeature`: bumping it makes the Shared tab reload.
        @Shared(.inMemory(ShareLinksRevision.key)) var shareLinksRevision = 0

        var accessMode: ShareAccessMode {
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
            expiresAt = now.addingTimeInterval(defaultExpiryDays * TimeInterval.day)
        }

        /// Full logical path of the shared item: parent path plus name, matching the
        /// server's `sourcePath` expectation.
        var sourcePath: String {
            itemPath.isEmpty ? itemName : "\(itemPath)/\(itemName)"
        }

        var isDirty: Bool {
            createdShare == nil && (
                label != itemName || accessChoice != .canDownload || target != .anyone || isPasswordEnabled
                    || !password.isEmpty || hasTouchedExpiry || !selectedUserIDs.isEmpty
            )
        }

        var isCreating: Bool {
            step == .creating
        }

        var createdShare: CreatedShare? {
            if case let .created(share) = step {
                return share
            }
            return nil
        }

        /// Only the form makes a link: never a second one while the first is on its way or made.
        var isCreateEnabled: Bool {
            guard step == .form else { return false }
            if target == .users {
                return !selectedUserIDs.isEmpty
            }
            return true
        }

        var isPasswordMissing: Bool {
            target == .anyone && isPasswordEnabled && password.isEmpty
        }

        var shareLink: URL? {
            createdShare.flatMap { URL(string: $0.share.shareLink(serverURL: serverURL)) }
        }

        var directLink: URL? {
            createdShare.flatMap { URL(string: $0.share.directLink(serverURL: serverURL, mode: directLinkMode)) }
        }

        var shareLinkText: String {
            (shareLink ?? createdShare?.shareUrl)?.absoluteString ?? ""
        }

        var directLinkText: String {
            (directLink ?? createdShare?.directFileUrl)?.absoluteString ?? ""
        }

        func text(for field: CopiedField) -> String {
            switch field {
            case .shareLink: shareLinkText
            case .directLink: directLinkText
            }
        }

        mutating func refuse(_ error: EditShareFeature.FieldError) {
            fieldError = error
            refusedSubmits += 1
        }

        mutating func expiryTouched() {
            hasTouchedExpiry = true
            clearErrors()
        }

        mutating func clearErrors() {
            errorMessage = nil
            fieldError = nil
        }

        var recipients: [User] {
            shareableUsers.filter { selectedUserIDs.contains($0.id) }
        }

        var recipientNames: String {
            let names = recipients.map(\.displayLabel)
            return names.isEmpty ? L10n.CreateShare.summarySpecificPeople : names.joined(separator: ", ")
        }

        var isExpiryEnabled: Bool {
            expiryPreset != .never
        }

        var expiryChipText: String? {
            createdShare?.share.expiryChipText()
        }

        var expiryDetailText: String? {
            createdShare?.share.expiryDetailText()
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
        case expiryPresetButtonTapped(EditShareFeature.ExpiryPreset)
        case expiresAtChanged(Date)
        case directLinkModeChanged(DirectLinkMode)
        case userToggled(User.ID)
        case shareableUsersResponse(Result<[User], FilesClientError>)
        case copyButtonTapped(CopiedField)
        case copyFeedbackExpired
        case createButtonTapped
        case createResponse(Result<CreatedShare, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.date) var date
    @Dependency(\.calendar) var calendar
    @Dependency(\.continuousClock) var clock
    @Dependency(\.pasteboard) var pasteboard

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
                    guard shouldCheckWritability,
                          let listing = try? await filesClient.browse(serverURL, isDirectory ? source : folder)
                    else { return }
                    let isReadOnly = !isDirectory && listing.items.first { $0.name == name }?.readOnly != nil
                    await send(.writabilityResponse(listing.access.canWrite && !isReadOnly))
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
                state.expiryPreset = .custom
                state.expiresAt = expiresAt
                return .none

            case let .labelChanged(label):
                state.label = label
                return .none

            case let .accessChoiceChanged(choice):
                state.permissions = choice.applied(to: state.permissions, from: state.accessChoice)
                state.accessChoice = choice
                state.clearErrors()
                return .none

            case let .permissionsChanged(permissions):
                state.permissions = permissions
                return .none

            case let .targetChanged(target):
                state.target = target
                state.permissions.showsVersions = target == .users
                state.permissions.canDownloadVersions = target == .users
                state.clearErrors()
                return state.loadUsersIfNeeded(filesClient, as: Action.shareableUsersResponse)

            case let .shareableUsersResponse(result):
                state.apply(shareableUsers: result)
                return .none

            case let .userToggled(id):
                state.toggleUser(id)
                return .none

            case let .passwordEnabledChanged(isEnabled):
                state.isPasswordEnabled = isEnabled
                state.clearErrors()
                return .none

            case let .passwordChanged(password):
                state.password = password
                state.clearErrors()
                return .none

            case let .expiryEnabledChanged(isEnabled):
                state.expiryPreset = isEnabled ? .custom : .never
                state.expiryTouched()
                return .none

            case let .expiryPresetButtonTapped(preset):
                state.expiryPreset = preset
                state.expiresAt = preset.date(after: date.now, calendar: calendar) ?? state.expiresAt
                state.expiryTouched()
                return .none

            case let .expiresAtChanged(date):
                state.expiresAt = date
                if state.isExpiryEnabled { state.expiryPreset = .custom }
                state.expiryTouched()
                return .none

            case let .directLinkModeChanged(mode):
                state.directLinkMode = mode
                return .none

            case let .copyButtonTapped(field):
                state.copied = field
                let clock = clock
                let pasteboard = pasteboard
                let text = state.text(for: field)
                return .run { send in
                    await pasteboard.copy(text)
                    try await clock.sleep(for: .seconds(Self.copyFeedbackSeconds))
                    await send(.copyFeedbackExpired, animation: DSMotion.quickFade)
                }
                .cancellable(id: CancelID.copyFeedback, cancelInFlight: true)

            case .copyFeedbackExpired:
                state.copied = nil
                return .none

            case .createButtonTapped:
                guard state.isCreateEnabled else { return .none }
                // Turning protection on but leaving the field blank would otherwise send no
                // password and quietly create an unprotected share, the opposite of intent.
                if state.isPasswordMissing {
                    state.refuse(.passwordRequired)
                    return .none
                }
                if state.isExpiryEnabled, state.expiresAt <= date.now {
                    state.refuse(.pastExpiration)
                    return .none
                }
                state.step = .creating
                state.clearErrors()
                let request = state.request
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

extension CreateShareLinkFeature.State: Identifiable {
    public var id: String {
        "\(itemPath)/\(itemName)"
    }

    var request: CreateShareLinkRequest {
        CreateShareLinkRequest(
            sourcePath: sourcePath,
            label: label.trimmed.isEmpty ? nil : label.trimmed,
            accessMode: accessMode,
            target: target,
            password: target == .anyone && isPasswordEnabled && !password.isEmpty ? password : nil,
            userIds: target == .users ? Array(selectedUserIDs) : [],
            expiresAt: isExpiryEnabled ? expiresAt : nil,
            permissions: permissions
        )
    }
}
