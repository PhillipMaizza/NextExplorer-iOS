import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

extension FavoritesFeature {
    func reduceSearchResultTappedAndSearchResultEnclosingFolderTapped(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case let .searchResultButtonTapped(result):
            guard !result.isDirectory else {
                return .send(.stack(.folderPushed(path: result.id, title: result.name)))
            }
            let item = offlineFileStore.pinned(to: state.cacheScope).matchingPinnedCopy(
                result.previewItem(openedAt: date.now)
            )
            let host = BrowseFeature.State.previewHost(
                for: item,
                serverURL: state.serverURL,
                folderTitle: result.enclosingFolderTitle
            )
            return .send(.previewCover(.opened(host, item: item)))

        case let .searchResultEnclosingFolderButtonTapped(result):
            return .send(.stack(.folderPushedAndRevealed(
                path: result.path,
                title: result.enclosingFolderTitle,
                itemID: result.id
            )))

        case let .stack(.delegate(.browse(.downloadRequested(items)))),
             let .previewCover(.delegate(.downloadRequested(items))):
            return .send(.delegate(.downloadRequested(items)))

        case let .stack(.delegate(.browse(.offlinePinRequested(items)))),
             let .previewCover(.delegate(.offlinePinRequested(items))):
            return .send(.delegate(.offlinePinRequested(items)))

        case let .stack(.delegate(.browse(.offlineUnpinRequested(path)))),
             let .previewCover(.delegate(.offlineUnpinRequested(path))):
            return .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .stack(.delegate(.browse(.saveRequested(requests)))),
             let .previewCover(.delegate(.saveRequested(requests))):
            return .send(.delegate(.saveRequested(requests)))

        default:
            return reduceViewSharesFromPreviewTappedAndPreviewHost(&state, action)
        }
    }

    func reduceViewSharesFromPreviewTappedAndPreviewHost(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .previewCover(.delegate(.goToSharedTab)):
            return .send(.delegate(.goToSharedTab))

        case .previewCover(.delegate(.renamed)), .previewCover(.delegate(.removed)):
            return .send(.search(.searchRetryButtonTapped))

        case .previewCover:
            return .none

        case let .preferenceToggled(key, value):
            return .syncPreference(key, value, in: state.$preferences, serverURL: state.serverURL)

        case .selectModeToggled:
            state.isSelecting.toggle()
            state.selectedFavoriteIDs = []
            return .none

        case let .itemSelectionToggled(id):
            state.selectedFavoriteIDs.formSymmetricDifference([id])
            return .none

        case let .selectionSwept(ids):
            guard state.isSelecting else { return .none }
            state.selectedFavoriteIDs = ids.intersection(state.favorites.map(\.id))
            return .none

        case .selectAllButtonTapped:
            state.selectedFavoriteIDs = Set(state.displayedFavorites.map(\.id))
            return .none

        default:
            return reduceDeselectAllTappedAndBulkRemoveTapped(&state, action)
        }
    }

    func reduceDeselectAllTappedAndBulkRemoveTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deselectAllButtonTapped:
            state.selectedFavoriteIDs = []
            return .none

        case .bulkRemoveButtonTapped:
            guard !state.selectedFavoriteIDs.isEmpty else { return .none }
            state.bulkRemovePhase = .confirming
            return .none

        case .bulkRemoveCancelled:
            state.bulkRemovePhase = .idle
            return .none

        case .bulkRemoveConfirmed:
            state.actionErrorMessage = nil
            return confirmBulkRemove(&state)

        case let .bulkRemoveResponse(removedPaths, attempted):
            let failed = state.favorites.filter {
                state.selectedFavoriteIDs.contains($0.id) && !removedPaths.contains($0.path)
            }
            let search = replaceFavorites(state.favorites.filter { !removedPaths.contains($0.path) }, in: &state)
            if removedPaths.count < attempted {
                state.actionErrorMessage = failed.count == 1 && attempted - removedPaths.count == 1
                    ? L10n.Favorites.removeFailedNamed(failed[0].displayName)
                    : L10n.Favorites.removeFailedCount(attempted - removedPaths.count)
            }
            state.isSelecting = false
            state.selectedFavoriteIDs = []
            syncCache(state)
            guard let infoID = state.infoItem?.id, removedPaths.contains(infoID) else { return search }
            return .merge(search, closeInfo(&state))

        default:
            return reduceStackDelegates(&state, action)
        }
    }
}
