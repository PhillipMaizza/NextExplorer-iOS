import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation

@Reducer
public struct BrowseDeleteFeature {
    public struct State: Equatable, Sendable, BrowseScreenScoped {
        var phase: Phase = .idle
        var bulkDeleteProgress: Double?
        var keptDeletes: [BrowseFeature.KeptDelete] = []
        var inFlight: BrowseFeature.State.InFlightWork = []
        var deletingIDs: Set<FileItem.ID> = []
        var serverURL: URL
        var directoryPath: String
    }

    enum Phase: Equatable, Sendable {
        case idle
        case confirming(Target, BrowseFeature.DeleteImpactCheck)
    }

    public enum Target: Equatable, Sendable {
        case item(FileItem)
        case selection([FileItem])
    }

    public enum Action: Equatable, Sendable {
        case deleteRequested(Target)
        case deleteConfirmedAfterPreview(permanent: Bool)
        case deleteCancelled
        case deleteConfirmed(permanent: Bool)
        /// The prompt about items the trash refused: delete them for good, or leave them.
        case keptDeletePermanentlyConfirmed(screenWork: BrowseFeature.State.InFlightWork)
        case keptDeleteDismissed
        case deleteImpactResponse(Result<DeleteImpact, FilesClientError>)
        case deleteResponse(Result<BrowseFeature.DeleteResult, FilesClientError>, of: FileItem.ID? = nil)
        case bulkDeleteConfirmed(permanent: Bool, screenWork: BrowseFeature.State.InFlightWork)
        case bulkDeleteStopped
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

    public var body: some ReducerOf<Self> {
        Reduce(reduceDelete)
    }

    func ask(_ state: inout State, _ target: Target) -> Effect<Action> {
        state.phase = .confirming(target, .checking)
        let items = switch target {
        case let .item(item): [item]
        case let .selection(items): items
        }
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
        guard let item = state.confirmingItem else { return .none }
        state.phase = .idle
        guard state.deletingIDs.insert(item.id).inserted else { return .none }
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
                try await filesClient.deleteResult(serverURL, [item], permanent: permanent)
            }, of: item.id), animation: DSMotion.listDiff)
        }
    }

    func confirmBulk(
        _ state: inout State,
        claim: BrowseFeature.State.InFlightWork,
        permanent: Bool = false
    ) -> Effect<Action> {
        guard case let .confirming(.selection(itemsToDelete), _) = state.phase else { return .none }
        state.phase = .idle
        guard !claim.isEmpty else { return .none }
        state.inFlight.formUnion(claim)
        state.bulkDeleteProgress = 0
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            // Animated so the rows visibly slide out of the list rather than popping,
            // since removal happens on the server round trip, not the confirm tap itself.
            try await send(.bulkDeleteResponse(apiResult {
                try await withProgressActions(
                    send: send,
                    action: Action.bulkDeleteProgressed
                ) { onProgress in
                    try await filesClient.deleteResult(
                        serverURL, itemsToDelete, permanent: permanent, onProgress: onProgress
                    )
                }
            }), animation: DSMotion.listDiff)
        }
        .cancellable(id: state.cancelID(.bulkDelete))
    }

    /// The items the trash refused, deleted for good after the user agreed.
    func deleteKeptPermanently(_ state: inout State, claim: BrowseFeature.State.InFlightWork) -> Effect<Action> {
        let items = state.keptDeletes.map(\.item)
        state.keptDeletes = []
        guard !claim.isEmpty else { return .none }
        state.inFlight.formUnion(claim)
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.deleteResponse(apiResult {
                try await filesClient.deleteResult(serverURL, items, permanent: true)
            }), animation: DSMotion.listDiff)
        }
    }

    func reduceDelete(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .deleteRequested(target):
            return ask(&state, target)

        case let .deleteConfirmedAfterPreview(permanent):
            return confirm(&state, deferred: true, permanent: permanent)

        case .deleteCancelled:
            state.phase = .idle
            return .cancel(id: state.cancelID(.deleteImpact))

        case let .deleteImpactResponse(.success(impact)):
            return check(&state, .loaded(impact))

        case .deleteImpactResponse(.failure):
            return check(&state, .unavailable)

        case let .deleteConfirmed(permanent):
            return confirm(&state, permanent: permanent)

        case .keptDeletePermanentlyConfirmed:
            return deleteKeptPermanently(&state, claim: state.claim(for: action))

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
        case let .deleteResponse(.success(result), id):
            state.finishDelete(of: id)
            return .run { send in await send(.delegate(.deleted(result)), animation: DSMotion.listDiff) }

        case let .deleteResponse(.failure(error), id):
            state.finishDelete(of: id)
            return .send(.delegate(.failed(error)))

        case let .bulkDeleteConfirmed(permanent, _):
            return confirmBulk(&state, claim: state.claim(for: action), permanent: permanent)

        case .bulkDeleteStopped:
            guard state.bulkDeleteProgress != nil else { return .none }
            state.inFlight.remove(.bulkAction)
            state.bulkDeleteProgress = nil
            return .cancel(id: state.cancelID(.bulkDelete))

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

        case let .delegate(.deleted(result)), let .delegate(.bulkDeleted(result)):
            state.keptDeletes = result.kept
            return .none

        case .delegate, .deleteRequested, .deleteConfirmedAfterPreview, .deleteCancelled, .deleteImpactResponse,
             .deleteConfirmed, .keptDeletePermanentlyConfirmed, .keptDeleteDismissed:
            return .none
        }
    }
}

extension BrowseDeleteFeature.State {
    var confirmingItem: FileItem? {
        guard case let .confirming(.item(item), _) = phase else { return nil }
        return item
    }

    var confirmingSelection: [FileItem] {
        guard case let .confirming(.selection(items), _) = phase else { return [] }
        return items
    }

    mutating func finishDelete(of id: FileItem.ID?) {
        inFlight.remove(.fileAction)
        if let id {
            deletingIDs.remove(id)
        }
    }

    func claim(for action: BrowseDeleteFeature.Action) -> BrowseFeature.State.InFlightWork {
        switch action {
        case .deleteConfirmed, .deleteConfirmedAfterPreview:
            confirmingItem.map { deletingIDs.contains($0.id) } == false ? .fileAction : []
        case let .keptDeletePermanentlyConfirmed(screenWork):
            keptDeletes.isEmpty || screenWork.contains(.fileAction) ? [] : .fileAction
        case let .bulkDeleteConfirmed(_, screenWork):
            confirmingSelection.isEmpty || screenWork.contains(.bulkAction) ? [] : .bulkAction
        case .deleteRequested, .deleteCancelled, .keptDeleteDismissed, .deleteImpactResponse, .deleteResponse,
             .bulkDeleteStopped, .bulkDeleteProgressed, .bulkDeleteResponse, .delegate:
            []
        }
    }
}

extension BrowseFeature.State {
    var deleteConfirmationItem: FileItem? {
        delete.confirmingItem
    }

    var deleteImpactCheck: BrowseFeature.DeleteImpactCheck {
        guard case let .confirming(_, check) = delete.phase else { return .idle }
        return check
    }

    var isConfirmingBulkDelete: Bool {
        guard case .confirming(.selection, _) = delete.phase else { return false }
        return true
    }

    var bulkDeleteItems: [FileItem] {
        delete.confirmingSelection
    }
}

private extension FilesClient {
    func deleteResult(
        _ serverURL: URL,
        _ items: [FileItem],
        permanent: Bool,
        onProgress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> BrowseFeature.DeleteResult {
        let outcome = try await deleteItems(serverURL, items, permanent, onProgress)
        return BrowseFeature.DeleteResult(requested: items, outcome: outcome)
    }
}
