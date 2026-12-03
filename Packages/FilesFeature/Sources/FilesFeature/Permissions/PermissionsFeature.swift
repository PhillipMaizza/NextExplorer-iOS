import ComposableArchitecture
import CoreModels
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

/// Drives the "Permissions" sheet (`PermissionsSheet`) for one file or folder: view the
/// POSIX mode / owner / group from `GET /api/permissions/*`, then chmod and chown via
/// `POST /api/permissions/{chmod,chown}`. Every successful write refetches so the grid
/// reflects what actually stuck (a recursive `chmod` is best effort server side).
@Reducer
public struct PermissionsFeature {
    @ObservableState
    public struct State: Equatable, Identifiable, Sendable {
        public let serverURL: URL
        public let item: FileItem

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

        /// The grid as the 3 digit octal string `chmod` wants.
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
            let isValid = [ownerDraft, groupDraft].allSatisfy { draft in
                let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                return name.isEmpty || FilePermissions.isValidAccountName(name)
            }
            return isValid ? nil : L10n.Permissions.errorAccountName
        }

        public var isOwnershipDirty: Bool {
            guard let permissions else { return false }
            let owner = ownerDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            let group = groupDraft.trimmingCharacters(in: .whitespacesAndNewlines)
            return (!owner.isEmpty && owner != permissions.owner)
                || (!group.isEmpty && group != permissions.group)
        }
    }

    public enum SaveStep: CaseIterable, Equatable, Sendable {
        case idle
        case savingMode
        case savingModeThenOwnership
        case savingOwnership

        public var isSavingMode: Bool {
            self == .savingMode || self == .savingModeThenOwnership
        }

        public var isSavingOwnership: Bool {
            self == .savingOwnership
        }

        public var isBusy: Bool {
            self != .idle
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case permissionsResponse(Result<FilePermissions, FilesClientError>)
        case toggle(PermissionScope, PermissionRight)
        case numericChanged(String)
        case recursiveChanged(Bool)
        case ownerDraftChanged(String)
        case groupDraftChanged(String)
        case saveTapped
        case applyModeTapped
        case modeResponse(Result<Bool, FilesClientError>)
        case applyOwnershipTapped
        case ownershipResponse(Result<Bool, FilesClientError>)
    }

    @Dependency(\.filesClient) var filesClient

    private enum CancelID { case load, chmod, chown }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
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
                var rights = state.grid[scope] ?? []
                if rights.contains(right) {
                    rights.remove(right)
                } else {
                    rights.insert(right)
                }
                state.grid[scope] = rights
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

            case .saveTapped:
                guard state.isModeDirty else { return .send(.applyOwnershipTapped) }
                return applyMode(&state, thenOwnership: state.isOwnershipDirty)

            case .applyModeTapped:
                return applyMode(&state, thenOwnership: false)

            case .modeResponse(.success):
                let thenOwnership = state.saveStep == .savingModeThenOwnership
                state.saveStep = .idle
                guard thenOwnership else { return .send(.onAppear) }
                return .send(.applyOwnershipTapped)

            case let .modeResponse(.failure(error)):
                state.saveStep = .idle
                state.actionError = error.userMessage
                return .none

            case .applyOwnershipTapped:
                guard state.isOwnershipDirty, !state.saveStep.isBusy,
                      let permissions = state.permissions else { return .none }
                state.saveStep = .savingOwnership
                state.actionError = nil
                let owner = state.ownerDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                let group = state.groupDraft.trimmingCharacters(in: .whitespacesAndNewlines)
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

            case .ownershipResponse(.success):
                state.saveStep = .idle
                return .send(.onAppear)

            case let .ownershipResponse(.failure(error)):
                state.saveStep = .idle
                state.actionError = error.userMessage
                return .none
            }
        }
    }

    private func applyMode(_ state: inout State, thenOwnership: Bool) -> Effect<Action> {
        guard state.isModeDirty, !state.saveStep.isBusy else { return .none }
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
