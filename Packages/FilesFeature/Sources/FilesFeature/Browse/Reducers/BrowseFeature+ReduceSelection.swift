import ComposableArchitecture
import CoreModels
import Foundation
import Localization
import SwiftUI

extension BrowseFeature {
    func reduceSelection(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .preferenceToggled(key, value):
            return .syncPreference(key, value, in: state.$preferences, serverURL: state.serverURL)

        case .selectModeToggled:
            state.isSelecting.toggle()
            if !state.isSelecting {
                state.selectedItemIDs = []
            }
            return .none

        case let .itemSelectionToggled(id):
            state.selectedItemIDs.formSymmetricDifference([id])
            return .none

        case let .selectionSwept(ids):
            guard state.isSelecting else { return .none }
            state.selectedItemIDs = ids.intersection(state.items.ids)
            return .none

        case .selectAllButtonTapped:
            state.selectedItemIDs = Set(state.displayedItems.map(\.id))
            return .none

        case .deselectAllButtonTapped:
            state.selectedItemIDs = []
            return .none

        default:
            return reduceBulkDelete(&state, action)
        }
    }

    func reduceBulkDelete(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .bulkDeleteButtonTapped:
            let selected = state.selectedItems
            guard state.actions(for: selected).canDelete else { return .none }
            return .send(.delete(.deleteRequested(.selection(selected))))

        case .bulkDeleteCancelButtonTapped:
            guard state.bulkDeleteProgress != nil else { return .none }
            // The server stops where it was: what it already removed is gone, so read the folder again.
            return .merge(.send(.delete(.bulkDeleteStopped)), load(&state))

        case .bulkDeleteConfirmed:
            return .send(.delete(.bulkDeleteConfirmed(screenWork: state.inFlight)))

        case .bulkDeletePermanentlyConfirmed:
            return .send(.delete(.bulkDeletePermanentlyConfirmed(screenWork: state.inFlight)))

        case .keptDeletePermanentlyConfirmed:
            return .send(.delete(.keptDeletePermanentlyConfirmed(screenWork: state.inFlight)))

        case let .delete(.delegate(.bulkDeleted(result))):
            state.isSelecting = false
            state.selectedItemIDs = []
            return applyDeleteResult(&state, result)

        case let .delete(.delegate(.failed(error))):
            state.fileActionErrorMessage = error.userMessage
            return refetchAfterAmbiguousFailure(&state, error)

        default:
            return reduceBulkDownload(&state, action)
        }
    }

    func reduceBulkDownload(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .bulkDownloadButtonTapped:
            let targets = state.selectedItems
            guard state.actions(for: targets).canDownload else { return .none }
            leaveSelectMode(&state)
            if targets.contains(where: \.isDirectory), targets.contains(where: { !$0.isDirectory }) {
                state.bulkDownloadChoice = Array(targets)
                return .none
            }
            return startBulkDownloadOfSelection(&state, targets: Array(targets))

        case let .bulkDownloadChoiceMade(choice):
            guard let targets = state.bulkDownloadChoice else { return .none }
            state.bulkDownloadChoice = nil
            #if os(macOS)
                switch choice {
                case .oneArchive: return startArchiveDownload(&state, targets: targets)
                case .separateFiles: return startBulkDownload(&state, targets: targets)
                case nil: return .none
                }
            #else
                return .none
            #endif

        #if os(iOS)
            case let .bulkDownloadSaved(choice, destination):
                guard let targets = state.bulkDownloadChoice else { return .none }
                state.bulkDownloadChoice = nil
                return startDeviceDownload(state, targets: targets, choice: choice, destination: destination)
        #endif

        default:
            return reduceBulkFavoriteOffline(&state, action)
        }
    }

    func reduceBulkFavoriteOffline(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .bulkFavoriteButtonTapped:
            guard state.hasLoadedFavorites else { return .none }
            return startBulkFavorite(&state)

        case let .bulkFavoriteResponse(result):
            state.isBulkActionInFlight = false
            state.favoritePaths.formUnion(result.added)
            state.favoritePaths.subtract(result.removed)
            leaveSelectMode(&state)
            if result.failedCount > 0 {
                state.fileActionErrorMessage = L10n.Browse.bulkFavoriteFailed(result.failedCount, result.totalCount)
            }
            let didChangeAnything = !result.added.isEmpty || !result.removed.isEmpty
            return didChangeAnything ? .send(.delegate(.favoritesChanged)) : .none

        case .bulkOfflineButtonTapped:
            let targets = state.selectedItems
            guard !targets.isEmpty else { return .none }
            leaveSelectMode(&state)
            let toPin = state.actions(for: targets).canDownload
                ? targets.filter { !state.offlineItemIDs.contains($0.id) }
                : []
            if !toPin.isEmpty {
                return .concatenate(
                    .send(.offline(.kept(Set(toPin.map(\.id)), isPinned: true))),
                    .send(.delegate(.offlinePinRequested(Array(toPin))))
                )
            }
            return .send(.offline(.removalRequested(offlineRemoval(of: Array(targets), state: state))))

        default:
            return .none
        }
    }

    private func startBulkDownloadOfSelection(_ state: inout State, targets: [FileItem]) -> Effect<Action> {
        #if os(macOS)
            return startBulkDownload(&state, targets: targets)
        #else
            if targets.allSatisfy(\.isDirectory) {
                return startDeviceDownload(state, targets: targets, choice: .separateFiles, destination: .files)
            }
            return .send(.delegate(.downloadRequested(targets)))
        #endif
    }

    func leaveSelectMode(_ state: inout State) {
        if state.isSelecting {
            state.selectedItemIDs = []
        }
        state.isSelecting = false
    }
}
