import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

/// Drives editing an existing share (the pushed `EditSharePage` on iOS, `EditShareDialog` on the
/// Mac), saving via `PUT /api/shares/:id`. The shared path can't change; the password's current
/// value is never shown (only a hash exists server side), so the field is keep / change / remove.
@Reducer
public struct EditShareFeature {
    /// The expiry choices above the calendar. `never` turns expiry off; `custom` is any date the
    /// presets don't produce.
    public enum ExpiryPreset: CaseIterable, Equatable, Sendable {
        case never
        case day
        case month
        case custom
    }

    public enum Presentation: Equatable, Sendable {
        case sheet
        case popover(ShareEditKind)
    }

    public enum InlineChange: Equatable, Sendable {
        case access(ShareAccessChoice)
        case permissions(SharePermissions)
    }

    enum FieldError: Equatable, Sendable {
        case pastExpiration
        case passwordRequired
    }

    @ObservableState
    public struct State: Equatable, Identifiable, ShareRecipientsState {
        let serverURL: URL
        public let share: Share
        public let presentation: Presentation
        /// When the page opened: the reference for the days left line and for an expired share.
        let openedAt: Date
        /// The expiry the page opened on, which differs from the saved one for an expired share.
        let openedExpiryPreset: ExpiryPreset
        let openedExpiresAt: Date

        public var label: String
        public var accessChoice: ShareAccessChoice
        public var permissions: SharePermissions
        public var target: ShareTarget
        var expiryPreset: ExpiryPreset
        var expiresAt: Date
        var isPasswordEnabled: Bool
        var newPassword = ""

        var shareableUsers: IdentifiedArrayOf<User> = []
        var selectedUserIDs: Set<User.ID> = []
        var usersPhase: DataPhase = .idle

        public var stage = Stage.editing

        public enum Stage: Equatable, Sendable {
            case editing
            case confirmingDiscard
            case saving
        }

        public var isSaving: Bool {
            stage == .saving
        }

        var isConfirmingDiscard: Bool {
            stage == .confirmingDiscard
        }

        var fieldError: FieldError?
        public var errorMessage: String?
        @Shared(.inMemory(ShareLinksRevision.key)) var shareLinksRevision = 0

        public init(serverURL: URL, share: Share, now: Date, presentation: Presentation = .sheet) {
            self.serverURL = serverURL
            self.share = share
            self.presentation = presentation
            openedAt = now
            label = share.displayName
            accessChoice = ShareAccessChoice(accessMode: share.accessMode, permissions: share.permissions)
            permissions = share.permissions
            target = share.sharingType
            isPasswordEnabled = share.hasPassword
            selectedUserIDs = Set(share.permittedUserIds ?? [])
            let defaultExpiry = now.addingTimeInterval(CreateShareLinkFeature.defaultExpiryDays * Self.secondsPerDay)
            let opened: (preset: EditShareFeature.ExpiryPreset, date: Date) = switch share.expiresAt {
            case nil: (.never, defaultExpiry)
            case let date? where date <= now: (.custom, defaultExpiry)
            case let date?: (.custom, date)
            }
            expiryPreset = opened.preset
            expiresAt = opened.date
            openedExpiryPreset = opened.preset
            openedExpiresAt = opened.date
            if presentation == .popover(.limit) {
                target = .users
            }
        }

        public init(serverURL: URL, share: Share, now: Date, inline change: InlineChange) {
            self.init(serverURL: serverURL, share: share, now: now, presentation: .popover(.inline))
            switch change {
            case let .access(choice):
                permissions = choice.applied(to: permissions, from: accessChoice)
                accessChoice = choice
            case let .permissions(permissions):
                accessChoice = .custom
                self.permissions = permissions
            }
        }
    }

    public enum Action: Equatable, Sendable {
        case task
        case labelChanged(String)
        case accessChoiceChanged(ShareAccessChoice)
        case permissionsChanged(SharePermissions)
        case targetChanged(ShareTarget)
        case wantsPasswordChanged(Bool)
        case newPasswordChanged(String)
        case expiryPresetButtonTapped(ExpiryPreset)
        case expiryDaysButtonTapped(Int)
        case expiryEnabledChanged(Bool)
        case expiresAtChanged(Date)
        case userToggled(User.ID)
        case shareableUsersResponse(Result<[User], FilesClientError>)
        case cancelButtonTapped
        case discardConfirmed
        case discardCancelled
        case saveButtonTapped
        case saveResponse(Result<Share, FilesClientError>)
        case labelEditEnded
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case updated(Share)
            case saveFailed(String)
            case dismissed
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.date) var date
    @Dependency(\.calendar) var calendar
    @Dependency(\.dismiss) var dismiss

    private enum CancelID { case save }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                return state.loadUsersIfNeeded(filesClient, as: Action.shareableUsersResponse)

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
                state.errorMessage = nil
                clear(.passwordRequired, in: &state)
                return state.loadUsersIfNeeded(filesClient, as: Action.shareableUsersResponse)

            case let .shareableUsersResponse(result):
                state.apply(shareableUsers: result)
                return .none

            case let .userToggled(id):
                state.toggleUser(id)
                return .none

            case let .wantsPasswordChanged(isOn):
                state.isPasswordEnabled = isOn
                if !isOn {
                    state.newPassword = ""
                    clear(.passwordRequired, in: &state)
                }
                return .none

            case let .newPasswordChanged(password):
                state.newPassword = password
                clear(.passwordRequired, in: &state)
                return .none

            case let .expiryPresetButtonTapped(preset):
                state.expiryPreset = preset
                clear(.pastExpiration, in: &state)
                state.expiresAt = preset.date(after: state.openedAt, calendar: calendar) ?? state.expiresAt
                return .none

            case let .expiryDaysButtonTapped(days):
                state.expiryPreset = .custom
                clear(.pastExpiration, in: &state)
                if let presetDate = calendar.date(byAdding: .day, value: days, to: state.openedAt) {
                    state.expiresAt = presetDate
                }
                return .none

            case let .expiryEnabledChanged(isEnabled):
                state.expiryPreset = isEnabled ? .custom : .never
                clear(.pastExpiration, in: &state)
                return .none

            case let .expiresAtChanged(newDate):
                state.expiresAt = newDate
                state.expiryPreset = .custom
                clear(.pastExpiration, in: &state)
                return .none

            case .cancelButtonTapped:
                guard !state.isSaving else { return .none }
                guard state.hasEdits else { return leave() }
                state.stage = .confirmingDiscard
                return .none

            case .discardCancelled:
                if state.stage == .confirmingDiscard {
                    state.stage = .editing
                }
                return .none

            case .discardConfirmed:
                if state.stage == .confirmingDiscard {
                    state.stage = .editing
                }
                return leave()

            case .saveButtonTapped:
                let isInline = state.presentation == .popover(.inline)
                guard state.isSaveEnabled else {
                    return isInline && !state.isSaving ? .send(.delegate(.dismissed)) : .none
                }
                let rejection: FieldError? = state.isPasswordMissing
                    ? .passwordRequired
                    : state.isExpiryEnabled && state.expiresAt <= date.now ? .pastExpiration : nil
                if let rejection {
                    state.fieldError = rejection
                    return isInline ? .send(.delegate(.saveFailed(rejection.message))) : .none
                }
                state.stage = .saving
                state.fieldError = nil
                state.errorMessage = nil
                let request = UpdateShareRequest(
                    label: state.savedLabel,
                    accessMode: state.accessMode,
                    target: state.target,
                    expiresAt: state.isExpiryEnabled ? state.expiresAt : nil,
                    userIds: state.target == .users ? state.selectedUserIDs.sorted() : [],
                    password: state.passwordChange,
                    permissions: state.permissions
                )
                let serverURL = state.serverURL
                let shareID = state.share.id
                let filesClient = filesClient
                return .run { send in
                    try await send(.saveResponse(apiResult {
                        try await filesClient.updateShareLink(serverURL, shareID, request)
                    }))
                }
                .cancellable(id: CancelID.save, cancelInFlight: true)

            case let .saveResponse(.success(updated)):
                state.stage = .editing
                state.$shareLinksRevision.withLock { $0 += 1 }
                return .send(.delegate(.updated(updated)))

            case let .saveResponse(.failure(error)):
                state.stage = .editing
                state.errorMessage = error.userMessage
                return .send(.delegate(.saveFailed(error.userMessage)))

            case .labelEditEnded:
                guard state.presentation == .popover(.label) else { return .none }
                if state.hasChanges, !state.trimmedLabel.isEmpty {
                    return .send(.saveButtonTapped)
                }
                return .send(.delegate(.dismissed))

            case .delegate:
                return .none
            }
        }
    }

    private func leave() -> Effect<Action> {
        let dismiss = dismiss
        return .run { _ in await dismiss() }
    }

    private func clear(_ error: FieldError, in state: inout State) {
        if state.fieldError == error {
            state.fieldError = nil
        }
    }
}

extension EditShareFeature.ExpiryPreset {
    /// How far a preset reaches from now; nil for the two that set no date of their own.
    var component: Calendar.Component? {
        switch self {
        case .day: .day
        case .month: .month
        case .never, .custom: nil
        }
    }

    func date(after start: Date, calendar: Calendar) -> Date? {
        component.flatMap { calendar.date(byAdding: $0, value: 1, to: start) }
    }
}
