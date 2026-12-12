import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation

@Reducer
public struct BrowseDeleteFeature {
    public struct State: Equatable {
        var phase: Phase = .idle
        var bulkDeleteProgress: Double?
        var keptDeletes: [BrowseFeature.KeptDelete] = []
        var inFlight: BrowseFeature.State.InFlightWork = []
        var serverURL: URL
        var directoryPath: String
        var selectedItems: [FileItem] = []
    }

    public enum Phase: Equatable, Sendable {
        case idle
        case confirming(Target, BrowseFeature.DeleteImpactCheck)
    }

    public enum Target: Equatable, Sendable {
        case item(FileItem)
        case selection
    }

    public enum Action: Equatable, Sendable {
        case deleteCancelled
        case deleteConfirmed
        case deletePermanentlyConfirmed
        /// The prompt about items the trash refused: delete them for good, or leave them.
        case keptDeletePermanentlyConfirmed
        case keptDeleteDismissed
        case deleteImpactResponse(Result<DeleteImpact, FilesClientError>)
        case deleteResponse(Result<BrowseFeature.DeleteResult, FilesClientError>)
        case bulkDeleteCancelled
        case bulkDeleteConfirmed
        case bulkDeletePermanentlyConfirmed
        case bulkDeleteProgressed(Double)
        case bulkDeleteResponse(Result<BrowseFeature.DeleteResult, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case deleted(BrowseFeature.DeleteResult)
            case bulkDeleted(BrowseFeature.DeleteResult)
            case failed(FilesClientError)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceDelete)
    }

    func ask(_ state: inout State, _ target: Target, items: [FileItem]) -> Effect<Action> {
        state.phase = .confirming(target, .checking)
        guard !items.isEmpty else { return .none }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.deleteImpactResponse(apiResult {
                try await filesClient.deleteImpact(serverURL, items)
            }))
        }
        .cancellable(id: state.cancelID(.deleteImpact), cancelInFlight: true)
    }

    func confirm(_ state: inout State, deferred: Bool = false, permanent: Bool = false) -> Effect<Action> {
        guard case let .confirming(.item(item), _) = state.phase else { return .none }
        state.phase = .idle
        state.inFlight.insert(.fileAction)
        let serverURL = state.serverURL
        let filesClient = filesClient
        let clock = clock
        return .run { send in
            // `deferred`: let the preview cover finish dismissing first, so the row removal
            // animation plays on the list the user is now looking at.
            if deferred {
                try await clock.sleep(for: BrowseFeature.Constants.previewActionSettleDelay)
            }
            // Animated so the row visibly slides out of the list rather than popping,
            // since removal happens on the server round trip, not the confirm tap itself.
            try await send(.deleteResponse(apiResult {
                let outcome = try await filesClient.deleteItems(serverURL, [item], permanent, nil)
                return BrowseFeature.DeleteResult(requested: [item], outcome: outcome)
            }), animation: DSMotion.listDiff)
        }
    }

    func confirmBulk(_ state: inout State, permanent: Bool = false) -> Effect<Action> {
        state.phase = .idle
        guard !state.inFlight.contains(.bulkAction) else { return .none }
        let itemsToDelete = state.selectedItems
        guard !itemsToDelete.isEmpty else { return .none }
        state.inFlight.insert(.bulkAction)
        state.bulkDeleteProgress = 0
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            // Animated so the rows visibly slide out of the list rather than popping,
            // since removal happens on the server round trip, not the confirm tap itself.
            try await send(.bulkDeleteResponse(apiResult {
                let outcome = try await withProgressActions(
                    send: send,
                    action: Action.bulkDeleteProgressed
                ) { onProgress in
                    try await filesClient.deleteItems(serverURL, itemsToDelete, permanent, onProgress)
                }
                return BrowseFeature.DeleteResult(requested: itemsToDelete, outcome: outcome)
            }), animation: DSMotion.listDiff)
        }
        .cancellable(id: state.cancelID(.bulkDelete))
    }

    /// The items the trash refused, deleted for good after the user agreed.
    func deleteKeptPermanently(_ state: inout State) -> Effect<Action> {
        let items = state.keptDeletes.map(\.item)
        state.keptDeletes = []
        guard !items.isEmpty, !state.inFlight.contains(.fileAction) else { return .none }
        state.inFlight.insert(.fileAction)
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.deleteResponse(apiResult {
                let outcome = try await filesClient.deleteItems(serverURL, items, true, nil)
                return BrowseFeature.DeleteResult(requested: items, outcome: outcome)
            }), animation: DSMotion.listDiff)
        }
    }

    func reduceDelete(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deleteCancelled, .bulkDeleteCancelled:
            state.phase = .idle
            return .cancel(id: state.cancelID(.deleteImpact))

        case let .deleteImpactResponse(.success(impact)):
            return check(&state, .loaded(impact))

        case .deleteImpactResponse(.failure):
            return check(&state, .unavailable)

        case .deleteConfirmed:
            return confirm(&state)

        case .deletePermanentlyConfirmed:
            return confirm(&state, permanent: true)

        case .keptDeletePermanentlyConfirmed:
            return deleteKeptPermanently(&state)

        case .keptDeleteDismissed:
            state.keptDeletes = []
            return .none

        default:
            return reduceResponses(&state, action)
        }
    }

    private func check(_ state: inout State, _ check: BrowseFeature.DeleteImpactCheck) -> Effect<Action> {
        if case let .confirming(target, _) = state.phase {
            state.phase = .confirming(target, check)
        }
        return .none
    }

    func reduceResponses(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteResponse(.success(result)):
            state.inFlight.remove(.fileAction)
            return .run { send in await send(.delegate(.deleted(result)), animation: DSMotion.listDiff) }

        case let .deleteResponse(.failure(error)):
            state.inFlight.remove(.fileAction)
            return .send(.delegate(.failed(error)))

        case .bulkDeleteConfirmed:
            return confirmBulk(&state)

        case .bulkDeletePermanentlyConfirmed:
            return confirmBulk(&state, permanent: true)

        case let .bulkDeleteProgressed(fraction):
            state.bulkDeleteProgress = fraction
            return .none

        case let .bulkDeleteResponse(.success(result)):
            state.inFlight.remove(.bulkAction)
            state.bulkDeleteProgress = nil
            return .run { send in await send(.delegate(.bulkDeleted(result)), animation: DSMotion.listDiff) }

        case let .bulkDeleteResponse(.failure(error)):
            state.inFlight.remove(.bulkAction)
            state.bulkDeleteProgress = nil
            return .send(.delegate(.failed(error)))

        case .delegate, .deleteCancelled, .bulkDeleteCancelled, .deleteImpactResponse, .deleteConfirmed,
             .deletePermanentlyConfirmed, .keptDeletePermanentlyConfirmed, .keptDeleteDismissed:
            return .none
        }
    }
}

extension BrowseDeleteFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }
}

extension BrowseFeature.State {
    var deleteContext: BrowseDeleteFeature.State {
        get {
            BrowseDeleteFeature.State(
                phase: deletePhase,
                bulkDeleteProgress: bulkDeleteProgress,
                keptDeletes: keptDeletes,
                inFlight: inFlight,
                serverURL: serverURL,
                directoryPath: directoryPath,
                selectedItems: selectedItems
            )
        }
        set {
            deletePhase = newValue.phase
            bulkDeleteProgress = newValue.bulkDeleteProgress
            keptDeletes = newValue.keptDeletes
            inFlight = newValue.inFlight
        }
    }

    var deleteConfirmationItem: FileItem? {
        guard case let .confirming(.item(item), _) = deletePhase else { return nil }
        return item
    }

    var deleteImpactCheck: BrowseFeature.DeleteImpactCheck {
        guard case let .confirming(_, check) = deletePhase else { return .idle }
        return check
    }

    var isConfirmingBulkDelete: Bool {
        guard case .confirming(.selection, _) = deletePhase else { return false }
        return true
    }
}
