import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

@Reducer
public struct BrowseTransferFeature {
    @ObservableState
    public struct State: Equatable {
        @Presents var destinationPicker: DestinationPickerFeature.State?
        var transferSuccessMessage: String?
        var transferErrorMessage: String?
        var pendingTransferRetry: BrowseFeature.TransferRetry?
        var transferConflict: BrowseFeature.TransferConflict?
        var transferProgress: Double?
        var inFlight: BrowseFeature.State.InFlightWork = []
        var serverURL: URL
        var directoryPath: String
        var items: IdentifiedArrayOf<FileItem> = []
    }

    public enum Action: Equatable, Sendable {
        case run(BrowseFeature.TransferRetry)
        case pickDestination([FileItem], isCopy: Bool)
        case destinationPicker(PresentationAction<DestinationPickerFeature.Action>)
        case retryTransferTapped
        case transferConflictCheckResponse(Result<[FileItem], FilesClientError>)
        case transferConflictResolved(BrowseFeature.TransferConflictChoice?)
        case transferProgressed(Double)
        case transferCancelTapped
        case transferResponse(Result<BrowseFeature.TransferOutcome, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case transferred(BrowseFeature.TransferOutcome, sources: [FileItem])
            case failed(FilesClientError)
            case cancelled
        }
    }

    @Dependency(\.filesClient) var filesClient

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceTransfer)
            .ifLet(\.$destinationPicker, action: \.destinationPicker) {
                DestinationPickerFeature()
            }
    }

    func reduceTransfer(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .run(retry):
            return run(&state, retry: retry)

        case .pickDestination, .destinationPicker:
            return reducePicker(&state, action)

        case .retryTransferTapped:
            guard let retry = state.pendingTransferRetry else { return .none }
            return run(&state, retry: retry)

        case let .transferConflictCheckResponse(result):
            guard let retry = state.pendingTransferRetry else { return .none }
            switch result {
            case let .success(destinationItems):
                return resolve(
                    &state,
                    retry: retry,
                    colliding: BrowseFeature.collidingItems(for: retry, in: destinationItems)
                )
            case .failure:
                return perform(&state, retry: retry.resolved(.keepBoth))
            }

        default:
            return reduceTransferOutcome(&state, action)
        }
    }

    func reducePicker(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .pickDestination(items, isCopy):
            state.destinationPicker = DestinationPickerFeature.State(
                serverURL: state.serverURL,
                items: items,
                isCopy: isCopy
            )
            return .none

        case let .destinationPicker(.presented(.delegate(.confirmed(destination)))):
            guard let picker = state.destinationPicker else { return .none }
            state.destinationPicker = nil
            return run(&state, retry: BrowseFeature.TransferRetry(
                items: picker.items,
                destination: destination,
                operation: picker.purpose == .copy ? .copy : .move,
                shouldClearClipboard: false
            ))

        case .destinationPicker(.presented(.delegate(.cancelled))):
            state.destinationPicker = nil
            return .none

        case .destinationPicker:
            return .none

        default:
            return .none
        }
    }

    func reduceTransferOutcome(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .transferConflictResolved(choice):
            guard let conflict = state.transferConflict else { return .none }
            state.transferConflict = nil
            switch choice {
            case .replace:
                return perform(&state, retry: conflict.retry.resolved(.replace, replacing: conflict.collidingItems))
            case .keepBoth:
                return perform(&state, retry: conflict.retry.resolved(.keepBoth))
            case .none:
                state.pendingTransferRetry = nil
                return .none
            }

        case let .transferProgressed(fraction):
            state.transferProgress = fraction
            return .none

        case .transferCancelTapped:
            guard state.transferProgress != nil else { return .none }
            state.inFlight.remove(.fileAction)
            state.transferProgress = nil
            state.pendingTransferRetry = nil
            return .merge(.cancel(id: state.cancelID(.transfer)), .send(.delegate(.cancelled)))

        case let .transferResponse(.success(outcome)):
            let sources = state.pendingTransferRetry?.items ?? []
            state.inFlight.remove(.fileAction)
            state.transferProgress = nil
            state.pendingTransferRetry = nil
            state.transferErrorMessage = nil
            return .send(.delegate(.transferred(outcome, sources: sources)))

        case let .transferResponse(.failure(error)):
            state.inFlight.remove(.fileAction)
            state.transferProgress = nil
            state.transferErrorMessage = error.userMessage
            return .send(.delegate(.failed(error)))

        case .run, .pickDestination, .destinationPicker, .retryTransferTapped, .transferConflictCheckResponse,
             .delegate:
            return .none
        }
    }

    func run(_ state: inout State, retry: BrowseFeature.TransferRetry) -> Effect<Action> {
        guard !retry.items.isEmpty, !state.inFlight.contains(.fileAction) else { return .none }
        guard retry.resolution == .ask else { return perform(&state, retry: retry) }

        if retry.destination == state.directoryPath {
            return resolve(
                &state,
                retry: retry,
                colliding: BrowseFeature.collidingItems(for: retry, in: Array(state.items))
            )
        }

        state.inFlight.insert(.fileAction)
        state.transferProgress = 0
        state.transferErrorMessage = nil
        state.transferSuccessMessage = nil
        state.pendingTransferRetry = retry
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.transferConflictCheckResponse(apiResult {
                try await filesClient.browse(serverURL, retry.destination).items
            }))
        }
        .cancellable(id: state.cancelID(.transfer))
    }

    func resolve(
        _ state: inout State,
        retry: BrowseFeature.TransferRetry,
        colliding: [FileItem]
    ) -> Effect<Action> {
        guard !colliding.isEmpty else { return perform(&state, retry: retry.resolved(.keepBoth)) }
        state.inFlight.remove(.fileAction)
        state.transferProgress = nil
        state.pendingTransferRetry = retry
        state.transferConflict = BrowseFeature.TransferConflict(retry: retry, collidingItems: colliding)
        return .none
    }

    func perform(_ state: inout State, retry: BrowseFeature.TransferRetry) -> Effect<Action> {
        guard !retry.items.isEmpty else { return .none }
        state.inFlight.insert(.fileAction)
        state.transferProgress = 0
        state.transferErrorMessage = nil
        state.transferSuccessMessage = nil
        state.transferConflict = nil
        state.pendingTransferRetry = retry
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            try await send(.transferResponse(apiResult {
                if retry.resolution == .replace, !retry.itemsToReplace.isEmpty {
                    let outcome = try await filesClient.deleteItems(serverURL, retry.itemsToReplace, false, nil)
                    if let kept = outcome.kept(of: retry.itemsToReplace).first {
                        throw FilesClientError.serverMessage(
                            statusCode: BrowseFeature.Constants.replaceRefusedStatus,
                            message: L10n.Trash.replaceKept(kept.name)
                        )
                    }
                }
                let result = try await withProgressActions(
                    send: send,
                    action: Action.transferProgressed
                ) { onProgress in
                    try await filesClient.transferItems(
                        serverURL,
                        retry.items,
                        retry.destination,
                        retry.operation,
                        onProgress
                    )
                }
                return BrowseFeature.TransferOutcome(
                    result: result,
                    operation: retry.operation,
                    shouldClearClipboard: retry.shouldClearClipboard
                )
            }), animation: DSMotion.listDiff)
        }
        .cancellable(id: state.cancelID(.transfer))
    }
}

extension BrowseTransferFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }
}

extension BrowseFeature.State {
    var transferContext: BrowseTransferFeature.State {
        get {
            BrowseTransferFeature.State(
                destinationPicker: destinationPicker,
                transferSuccessMessage: transferSuccessMessage,
                transferErrorMessage: transferErrorMessage,
                pendingTransferRetry: pendingTransferRetry,
                transferConflict: transferConflict,
                transferProgress: transferProgress,
                inFlight: inFlight,
                serverURL: serverURL,
                directoryPath: directoryPath,
                items: items
            )
        }
        set {
            destinationPicker = newValue.destinationPicker
            transferSuccessMessage = newValue.transferSuccessMessage
            transferErrorMessage = newValue.transferErrorMessage
            pendingTransferRetry = newValue.pendingTransferRetry
            transferConflict = newValue.transferConflict
            transferProgress = newValue.transferProgress
            inFlight = newValue.inFlight
        }
    }
}
