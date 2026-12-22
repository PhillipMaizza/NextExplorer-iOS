import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import NXTFoundation

/// Drives the "Permissions" sheet (`PermissionsSheet`) for one file or folder: view the
/// POSIX mode / owner / group from `GET /api/permissions/*`, then chmod and chown via
/// `POST /api/permissions/{chmod,chown}`. Every successful write refetches so the grid
/// reflects what actually stuck (a recursive `chmod` is best effort server side).
@Reducer
public struct PermissionsFeature {
    @ObservableState
    public struct State: Equatable, Identifiable, Sendable {
        let serverURL: URL
        let item: FileItem

        public var permissions: FilePermissions?
        public var phase: DataPhase = .idle

        /// Editable rights grid, seeded from `permissions` on each load.
        public var grid: [PermissionScope: Set<PermissionRight>] = [:]
        public var recursive = false
        public var numericDraft = ""
        public var ownerDraft = ""
        public var groupDraft = ""

        public var saveStep = SaveStep.idle
        public var actionError: String?

        public var id: FileItem.ID {
            item.id
        }

        public init(serverURL: URL, item: FileItem) {
            self.serverURL = serverURL
            self.item = item
        }

        public var octalString: String {
            FilePermissions.octalString(from: grid)
        }

        public var isModeDirty: Bool {
            guard let original = permissions?.octalString else { return false }
            return octalString != original
        }

        public var isDirty: Bool {
            (isModeDirty || isOwnershipDirty) && FilePermissions.grid(fromOctal: numericDraft) != nil
                && ownershipError == nil
        }

        public var ownershipError: String? {
            ownerError ?? groupError
        }

        public var ownerError: String? { Self.accountNameError(ownerDraft) }
        public var groupError: String? { Self.accountNameError(groupDraft) }

        private static func accountNameError(_ draft: String) -> String? {
            let name = draft.trimmed
            return name.isEmpty || FilePermissions.isValidAccountName(name) ? nil : L10n.Permissions.errorAccountName
        }

        public var isOwnershipDirty: Bool {
            guard let permissions else { return false }
            let owner = ownerDraft.trimmed
            let group = groupDraft.trimmed
            return (!owner.isEmpty && owner != permissions.owner)
                || (!group.isEmpty && group != permissions.group)
        }
    }

    public enum SaveStep: CaseIterable, Equatable, Sendable {
        case idle
        case savingMode
        case savingModeThenOwnership
        case savingOwnership
        case savingOwnershipAfterMode

        var isBusy: Bool {
            self != .idle
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case retryButtonTapped
        case permissionsResponse(Result<FilePermissions, FilesClientError>)
        case toggle(PermissionScope, PermissionRight)
        case numericChanged(String)
        case recursiveChanged(Bool)
        case ownerDraftChanged(String)
        case groupDraftChanged(String)
        case saveButtonTapped
        case modeResponse(Result<Bool, FilesClientError>)
        case ownershipResponse(Result<Bool, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case load, chmod, chown }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear, .retryButtonTapped:
                state.phase = .loading
                let serverURL = state.serverURL
                let path = state.item.id
                let filesClient = filesClient
                return .run { send in
                    try await send(.permissionsResponse(apiResult {
                        try await filesClient.fetchPermissions(serverURL, path)
                    }))
                }
                .cancellable(id: CancelID.load, cancelInFlight: true)

            case let .permissionsResponse(.success(permissions)):
                state.phase = .loaded
                state.permissions = permissions
                state.grid = permissions.grid
                state.numericDraft = permissions.octalString
                state.recursive = false
                state.ownerDraft = permissions.owner
                state.groupDraft = permissions.group
                return .none

            case let .permissionsResponse(.failure(error)):
                state.phase = .failed(error.userMessage)
                return .none

            case let .toggle(scope, right):
                state.grid[scope, default: []].formSymmetricDifference([right])
                state.numericDraft = state.octalString
                state.actionError = nil
                return .none

            case let .numericChanged(text):
                state.numericDraft = text
                if let grid = FilePermissions.grid(fromOctal: text) {
                    state.grid = grid
                    state.actionError = nil
                }
                return .none

            case let .recursiveChanged(value):
                state.recursive = value
                return .none

            case let .ownerDraftChanged(value):
                state.ownerDraft = value
                state.actionError = nil
                return .none

            case let .groupDraftChanged(value):
                state.groupDraft = value
                state.actionError = nil
                return .none

            case .saveButtonTapped:
                guard state.isDirty, !state.saveStep.isBusy else { return .none }
                guard state.isModeDirty else { return applyOwnership(&state, step: .savingOwnership) }
                return applyMode(&state, thenOwnership: state.isOwnershipDirty)

            case .modeResponse(.success):
                guard state.saveStep == .savingModeThenOwnership else {
                    state.saveStep = .idle
                    return .send(.onAppear)
                }
                state.permissions = state.permissions?.applying(octal: state.octalString)
                return applyOwnership(&state, step: .savingOwnershipAfterMode)

            case let .modeResponse(.failure(error)):
                state.saveStep = .idle
                state.actionError = error.userMessage
                return .none

            case .ownershipResponse(.success):
                state.saveStep = .idle
                return .send(.onAppear)

            case let .ownershipResponse(.failure(error)):
                state.actionError = state.saveStep == .savingOwnershipAfterMode
                    ? L10n.Permissions.modeSavedOwnershipFailed + "\n" + error.userMessage
                    : error.userMessage
                state.saveStep = .idle
                return .none
            }
        }
    }

    private func applyOwnership(_ state: inout State, step: SaveStep) -> Effect<Action> {
        guard state.isOwnershipDirty, let permissions = state.permissions else {
            state.saveStep = .idle
            return .none
        }
        state.saveStep = step
        state.actionError = nil
        let owner = state.ownerDraft.trimmed
        let group = state.groupDraft.trimmed
        let ownerArg = (owner.isEmpty || owner == permissions.owner) ? nil : owner
        let groupArg = (group.isEmpty || group == permissions.group) ? nil : group
        let serverURL = state.serverURL
        let path = state.item.id
        let filesClient = filesClient
        return .run { send in
            try await send(.ownershipResponse(apiResult {
                try await filesClient.changeOwnership(serverURL, path, ownerArg, groupArg)
                return true
            }))
        }
        .cancellable(id: CancelID.chown, cancelInFlight: true)
    }

    private func applyMode(_ state: inout State, thenOwnership: Bool) -> Effect<Action> {
        state.saveStep = thenOwnership ? .savingModeThenOwnership : .savingMode
        state.actionError = nil
        let serverURL = state.serverURL
        let path = state.item.id
        let mode = state.octalString
        let recursive = state.recursive && state.item.isDirectory
        let filesClient = filesClient
        return .run { send in
            try await send(.modeResponse(apiResult {
                try await filesClient.changePermissions(serverURL, path, mode, recursive)
                return true
            }))
        }
        .cancellable(id: CancelID.chmod, cancelInFlight: true)
    }
}
