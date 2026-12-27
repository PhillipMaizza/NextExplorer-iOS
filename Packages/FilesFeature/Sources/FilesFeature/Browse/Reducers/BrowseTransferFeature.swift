import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import FolderPickerFeature
import Foundation
import Localization

@Reducer
public struct BrowseTransferFeature {
    @ObservableState
    public struct State: Equatable, Sendable, BrowseScreenScoped {
        @Presents var destinationPicker: DestinationPickerFeature.State?
        var transferSuccessMessage: String?
        var transferErrorMessage: String?
        var phase: BrowseFeature.TransferPhase = .idle
        var serverURL: URL
        var directoryPath: String
    }

    public enum Action: Equatable, Sendable {
        case run(BrowseFeature.TransferRetry, onScreen: [FileItem], screenWork: BrowseFeature.State.InFlightWork)
        case perform(BrowseFeature.TransferRetry)
        case pickDestination([FileItem], isCopy: Bool)
        case destinationPicker(PresentationAction<DestinationPickerFeature.Action>)
        case transferConflictCheckResponse(Result<[FileItem], FilesClientError>)
        case transferConflictResolved(BrowseFeature.TransferConflictChoice?)
        case transferProgressed(Double)
        case transferCancelButtonTapped
        case transferResponse(Result<BrowseFeature.TransferOutcome, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case transferred(BrowseFeature.TransferOutcome, sources: [FileItem])
            case failed(FilesClientError)
            case cancelled
            case destinationChosen(BrowseFeature.TransferRetry)
        }
    }

    @Dependency(\.filesClient) var filesClient

    public var body: some ReducerOf<Self> {
        Reduce(reduceTransfer)
            .ifLet(\.$destinationPicker, action: \.destinationPicker) {
                DestinationPickerFeature()
            }
    }

    func reduceTransfer(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .run(retry, onScreen, screenWork):
            return run(&state, retry: retry, onScreen: onScreen, screenWork: screenWork)

        case let .perform(retry):
            return perform(&state, retry: retry)

        case .pickDestination, .destinationPicker:
            return reducePicker(&state, action)

        case let .transferConflictCheckResponse(result):
            guard let retry = state.phase.retry else { return .none }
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

        case let .delegate(.transferred(outcome, _)):
            #if os(macOS)
                let isLandingOnScreen = BrowseFeature.trimmedPath(outcome.result.destination) == state.directoryPath
            #elseif os(iOS)
                let isLandingOnScreen = false
            #endif
            if !isLandingOnScreen {
                state.transferSuccessMessage = BrowseFeature.transferSuccessMessage(for: outcome)
            }
            return .none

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
            return .send(.delegate(.destinationChosen(BrowseFeature.TransferRetry(
                items: picker.items,
                destination: destination,
                operation: picker.purpose == .copy ? .copy : .move,
                shouldClearClipboard: false
            ))))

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
            guard case let .conflict(conflict) = state.phase else { return .none }
            state.phase = .idle
            switch choice {
            case .replace:
                return perform(&state, retry: conflict.retry.resolved(.replace, replacing: conflict.collidingItems))
            case .keepBoth:
                return perform(&state, retry: conflict.retry.resolved(.keepBoth))
            case .none:
                return .none
            }

        case let .transferProgressed(fraction):
            if case let .running(retry, _) = state.phase {
                state.phase = .running(retry, progress: fraction)
            }
            return .none

        case .transferCancelButtonTapped:
            guard state.phase.isRunning else { return .none }
            state.phase = .idle
            return .merge(.cancel(id: state.cancelID(.transfer)), .send(.delegate(.cancelled)))

        case let .transferResponse(.success(outcome)):
            let sources = state.phase.retry?.items ?? []
            state.phase = .idle
            state.transferErrorMessage = nil
            return .send(.delegate(.transferred(outcome, sources: sources)))

        case let .transferResponse(.failure(error)):
            state.phase = state.phase.retry.map(BrowseFeature.TransferPhase.failed) ?? .idle
            state.transferErrorMessage = error.message(titled: L10n.Error.transferFailed)
            return .send(.delegate(.failed(error)))

        case .run, .perform, .pickDestination, .destinationPicker, .transferConflictCheckResponse, .delegate:
            return .none
        }
    }

    func run(
        _ state: inout State,
        retry: BrowseFeature.TransferRetry,
        onScreen: [FileItem],
        screenWork: BrowseFeature.State.InFlightWork
    ) -> Effect<Action> {
        guard !retry.items.isEmpty, !screenWork.contains(.fileAction) else { return .none }
        guard retry.resolution == .ask else { return perform(&state, retry: retry) }

        if retry.destination == state.directoryPath {
            return resolve(
                &state,
                retry: retry,
                colliding: BrowseFeature.collidingItems(for: retry, in: onScreen)
            )
        }

        state.phase = .running(retry, progress: 0)
        state.transferErrorMessage = nil
        state.transferSuccessMessage = nil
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
        state.phase = .conflict(BrowseFeature.TransferConflict(retry: retry, collidingItems: colliding))
        return .none
    }

    func perform(_ state: inout State, retry: BrowseFeature.TransferRetry) -> Effect<Action> {
        guard !retry.items.isEmpty else { return .none }
        state.phase = .running(retry, progress: 0)
        state.transferErrorMessage = nil
        state.transferSuccessMessage = nil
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
    func claim(after action: BrowseTransferFeature.Action) -> BrowseFeature.State.InFlightWork {
        guard phase.isRunning else { return [] }
        return switch action {
        case let .run(retry, _, screenWork):
            retry.items.isEmpty || screenWork.contains(.fileAction) ? [] : .fileAction
        case let .perform(retry):
            retry.items.isEmpty ? [] : .fileAction
        case .transferConflictCheckResponse:
            .fileAction
        case .pickDestination, .destinationPicker, .transferConflictResolved, .transferProgressed,
             .transferCancelButtonTapped, .transferResponse, .delegate:
            []
        }
    }
}
