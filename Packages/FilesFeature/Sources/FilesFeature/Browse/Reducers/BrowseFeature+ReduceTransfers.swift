import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import Localization
import ShareUploads
import SwiftUI

extension BrowseFeature {
    func reduceSelectionActions(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .redoResponse(.success(entry)):
            state.isPerformingFileAction = false
            state.$undoStack.withLock { $0.record(entry) }
            state.selectChanged(entry, isUndone: false)
            return contentsChanged(by: entry)

        case let .undoResponse(.failure(error)), let .redoResponse(.failure(error)):
            state.isPerformingFileAction = false
            state.fileActionErrorMessage = error.userMessage
            return .send(.delegate(.directoryContentsChanged))

        case .duplicateSelectionTapped:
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

        case .deleteSelectionTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canDelete else { return .none }
            return items.count == 1 ? .send(.deleteTapped(items[0])) : .send(.bulkDeleteTapped)

        case .renameSelectionTapped:
            let items = state.selectedItems
            guard state.actions(for: items).canRename else { return .none }
            return .send(.renameTapped(items[0]))

        default:
            return reduceDropAndInfoSelection(&state, action)
        }
    }

    func reduceDropAndInfoSelection(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .itemsDroppedOnFolder(ids, folder):
            guard folder.isDirectory, state.access?.canDelete ?? false else { return .none }
            let items = state.items.filter { item in
                ids.contains(item.id) && item.id != folder.id && !folder.id.hasPrefix(item.id + "/")
            }
            return runTransfer(TransferRetry(
                items: Array(items), destination: folder.id, operation: .move, shouldClearClipboard: false
            ))

        case .infoSelectionTapped:
            if state.isSearching {
                guard !state.isInspectorOpen else { return .send(.inspector(.infoDismissed)) }
                let close = closeInfo(&state)
                state.infoSource = .search(nil)
                return close
            }
            let items = state.selectedItems
            #if os(macOS)
                guard !state.directoryPath.isEmpty else { return .none }
                if items.count > 1 {
                    return state.isInfoShowingSelection ? .send(.inspector(.infoDismissed)) : showSelectionInfo(&state)
                }
            #endif
            guard let item = items.count == 1 ? items.first : items.isEmpty ? state.folderItem(now: date.now) : nil
            else { return .none }
            if state.infoItem?.id == item.id {
                return .send(.inspector(.infoDismissed))
            }
            return .send(.inspector(.infoTapped(item)))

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
            #if os(macOS)
                let isLandingOnScreen = Self.trimmedPath(outcome.result.destination) == state.directoryPath
            #elseif os(iOS)
                let isLandingOnScreen = false
            #endif
            if !isLandingOnScreen {
                state.transferSuccessMessage = Self.transferSuccessMessage(for: outcome)
            }
            let movedFavorites = outcome.operation == .move
                ? sources.map { repointFavorites(&state, from: $0.id, to: nil) }.contains(true)
                : false
            applyTransfer(&state, outcome: outcome, sources: sources)
            awaitArrivals(&state, from: outcome.result)
            return .merge(
                .send(.delegate(.directoryContentsChanged)),
                movedFavorites ? .send(.delegate(.favoritesChanged)) : .none
            )

        case let .transfer(.delegate(.failed(error))):
            return refetchAfterAmbiguousFailure(&state, error)

        case .transfer(.delegate(.cancelled)):
            return load(&state)

        default:
            return .none
        }
    }
}
