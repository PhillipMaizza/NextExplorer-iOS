import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import ShareUploads
import SwiftUI

extension BrowseFeature {
    private func reversalFailed(_ state: inout State, message: String) -> Effect<Action> {
        state.isPerformingFileAction = false
        state.fileActionErrorMessage = message
        return .send(.delegate(.directoryContentsChanged))
    }

    func reduceSelectionActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .redoResponse(.success(entry)):
            state.isPerformingFileAction = false
            state.$undoStack.withLock { $0.record(entry) }
            state.selectChanged(entry, isUndone: false)
            return contentsChanged(by: entry)

        case let .undoLeftToRepeat(entry):
            state.$undoStack.withLock { $0.record(entry) }
            return .none

        case let .redoLeftToRepeat(entry):
            state.$redoStack.withLock { $0.record(entry) }
            return .none

        case let .undoResponse(.failure(error)):
            return reversalFailed(&state, message: error.message(titled: L10n.Error.undoFailed))

        case let .redoResponse(.failure(error)):
            return reversalFailed(&state, message: error.message(titled: L10n.Error.redoFailed))

        case .duplicateSelectionButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canDuplicate else { return .none }
            let retry = TransferRetry(
                items: items,
                destination: state.directoryPath,
                operation: .copy,
                shouldClearClipboard: false,
                resolution: .keepBoth
            )
            return retry.items.isEmpty ? .none : .send(.transfer(.perform(retry)))

        case .deleteSelectionButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canDelete else { return .none }
            return items.count == 1 ? .send(.deleteButtonTapped(items[0])) : .send(.bulkDeleteButtonTapped)

        case .renameSelectionButtonTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canRename else { return .none }
            return .send(.renameButtonTapped(items[0]))

        default:
            return reduceDropAndInfoSelection(&state, action)
        }
    }

    func reduceDropAndInfoSelection(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .itemsDroppedOnFolder(ids, folder):
            guard folder.isDirectory, state.access?.canDelete ?? false else { return .none }
            let dropped = Set(ids)
            let items = state.items.filter { item in
                dropped.contains(item.id) && item.id != folder.id && !folder.id.hasPrefix(item.id + "/")
            }
            return runTransfer(state, TransferRetry(
                items: Array(items), destination: folder.id, operation: .move, shouldClearClipboard: false
            ))

        case .infoSelectionButtonTapped:
            if state.isSearching {
                guard !state.isInspectorOpen else { return .send(.inspector(.infoDismissed)) }
                return .send(.inspector(.searchPanelOpened))
            }
            let items = state.selectedItems
            #if os(macOS)
                guard !state.directoryPath.isEmpty else { return .none }
                if items.count > 1 {
                    return state.isInfoShowingSelection
                        ? .send(.inspector(.infoDismissed))
                        : .send(.inspector(.selectionInfoShown))
                }
            #endif
            guard let item = items.count == 1 ? items.first : items.isEmpty ? state.folderItem(now: date.now) : nil
            else { return .none }
            if state.infoItem?.id == item.id {
                return .send(.inspector(.infoDismissed))
            }
            return .send(.inspector(.infoButtonTapped(item)))

        default:
            return reduceTransferDelegates(&state, action)
        }
    }

    func reduceTransferDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .transfer(.delegate(.transferred(outcome, sources))):
            if outcome.shouldClearClipboard {
                state.$clipboard.withLock { $0 = nil }
            }
            let movedFavorites = outcome.operation == .move
                ? sources.map { repointFavorites(&state, from: $0.id, to: nil) }.contains(true)
                : false
            applyTransfer(&state, outcome: outcome, sources: sources)
            awaitArrivals(&state, from: outcome.result)
            let moved = Set(outcome.result.items.filter { !$0.isSkipped }.map { Self.trimmedPath($0.from) })
            return .merge(
                outcome.operation == .move && state.hasSearchState
                    ? .send(.search(.resultsDropped(moved)))
                    : .none,
                .send(.delegate(.directoryContentsChanged)),
                movedFavorites ? .send(.delegate(.tab(.favoritesChanged))) : .none
            )

        case let .transfer(.delegate(.failed(error))):
            return refetchAfterAmbiguousFailure(&state, error)

        case .transfer(.delegate(.cancelled)):
            return load(&state)

        case let .transfer(.delegate(.destinationChosen(retry))):
            return runTransfer(state, retry)

        case .retryTransferButtonTapped:
            guard let retry = state.transfer.phase.retry else { return .none }
            return runTransfer(state, retry)

        default:
            return .none
        }
    }
}
