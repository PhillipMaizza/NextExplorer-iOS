import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

extension FavoritesFeature {
    func reduceFileSearchResponseAndSearchCategoryToggled(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .fileSearchResponse(.success(results), _):
            state.fileSearchResults = IdentifiedArray(
                SearchTerm(state.searchQuery).ranked(results), id: \.id, uniquingIDsWith: { first, _ in first }
            )
            state.searchPhase = .loaded
            state.selectedSearchCategories.formIntersection(state.availableSearchCategories)
            return .none

        case let .searchCategoryToggled(category):
            state.selectedSearchCategories.formSymmetricDifference([category])
            return .none

        case .searchFilterCleared:
            state.selectedSearchCategories = []
            return .none

        case let .fileSearchResponse(.failure(error), _):
            if state.fileSearchResults == nil {
                state.searchPhase = .failure(error)
            } else {
                state.searchPhase = .loaded
                state.actionErrorMessage = error.userMessage
            }
            return .none

        case .searchRetryTapped:
            return favoriteSearch(&state, isDebounced: false)

        case .computeSearchOnDevice:
            return .searchOnDevice(
                state.fileSearchResults?.elements ?? [],
                ids: &state.searchOnDeviceIDs,
                store: offlineFileStore.pinned(to: state.cacheScope),
                cancelID: CancelID.searchOnDevice
            ) { .searchOnDeviceComputed($0) }

        case let .searchOnDeviceComputed(ids):
            state.searchOnDeviceIDs = ids
            return .none

        default:
            return reduceSearchResultTappedAndSearchResultEnclosingFolderTapped(&state, action)
        }
    }

    func reduceSearchResultTappedAndSearchResultEnclosingFolderTapped(
        _ state: inout State,
        _ action: Action
    ) -> Effect<Action> {
        switch action {
        case let .searchResultTapped(result):
            guard !result.isDirectory else {
                pushFolder(result.id, title: result.name, in: &state)
                return .none
            }
            let item = offlineFileStore.pinned(to: state.cacheScope).matchingPinnedCopy(
                result.previewItem(openedAt: date.now)
            )
            state.previewHost = .previewHost(
                for: item,
                serverURL: state.serverURL,
                folderTitle: result.enclosingFolderTitle
            )
            return .send(.previewHost(.presented(.rowTapped(item))))

        case let .searchResultEnclosingFolderTapped(result):
            pushFolder(result.path, title: result.enclosingFolderTitle, in: &state)
            BrowseNavigation.reveal(.select(result.id), on: &state.path)
            return .none

        case let .path(.element(id: _, action: .delegate(.downloadRequested(items)))),
             let .previewHost(.presented(.delegate(.downloadRequested(items)))):
            return .send(.delegate(.downloadRequested(items)))

        case let .path(.element(id: _, action: .delegate(.offlinePinRequested(items)))),
             let .previewHost(.presented(.delegate(.offlinePinRequested(items)))):
            return .send(.delegate(.offlinePinRequested(items)))

        case let .path(.element(id: _, action: .delegate(.offlineUnpinRequested(path)))),
             let .previewHost(.presented(.delegate(.offlineUnpinRequested(path)))):
            return .send(.delegate(.offlineUnpinRequested(path: path)))

        case let .path(.element(id: _, action: .delegate(.saveRequested(requests)))),
             let .previewHost(.presented(.delegate(.saveRequested(requests)))):
            return .send(.delegate(.saveRequested(requests)))

        case .previewHost(.presented(.previewDismissed)):
            guard state.previewHost?.previewItem == nil else { return .none }
            state.previewHost = nil
            return .none

        default:
            return reduceViewSharesFromPreviewTappedAndPreviewHost(&state, action)
        }
    }

    func reduceViewSharesFromPreviewTappedAndPreviewHost(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .viewSharesFromPreviewTapped:
            guard state.previewHost?.hasOpenOfficeEditor != true else {
                return .merge(.send(.previewHost(.presented(.previewDismissed))), .send(.delegate(.goToSharedTab)))
            }
            state.previewHost = nil
            return .send(.delegate(.goToSharedTab))

        case .previewHost(.presented(.renameResponse(.success))):
            return .send(.searchRetryTapped)

        case let .previewHost(.presented(.deleteResponse(.success(result)))) where !result.removedIDs.isEmpty:
            state.previewHost = nil
            return .send(.searchRetryTapped)

        case .previewHost:
            return .none

        case let .preferenceToggled(key, value):
            return .syncPreference(key, value, in: state.$preferences, serverURL: state.serverURL)

        case .selectModeToggled:
            state.isSelecting.toggle()
            state.selectedFavoriteIDs = []
            return .none

        case let .itemSelectionToggled(id):
            if state.selectedFavoriteIDs.contains(id) {
                state.selectedFavoriteIDs.remove(id)
            } else {
                state.selectedFavoriteIDs.insert(id)
            }
            return .none

        case let .selectionSwept(ids):
            guard state.isSelecting else { return .none }
            state.selectedFavoriteIDs = ids.intersection(state.favorites.map(\.id))
            return .none

        case .selectAllTapped:
            state.selectedFavoriteIDs = Set(state.displayedFavorites.map(\.id))
            return .none

        default:
            return reduceDeselectAllTappedAndBulkRemoveTapped(&state, action)
        }
    }

    func reduceDeselectAllTappedAndBulkRemoveTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .deselectAllTapped:
            state.selectedFavoriteIDs = []
            return .none

        case .bulkRemoveTapped:
            guard !state.selectedFavoriteIDs.isEmpty else { return .none }
            state.bulkRemovePhase = .confirming
            return .none

        case .bulkRemoveCancelled:
            state.bulkRemovePhase = .idle
            return .none

        case .bulkRemoveConfirmed:
            state.actionErrorMessage = nil
            return confirmBulkRemove(&state)

        case let .bulkRemoveResponse(removedPaths):
            let attempted = state.selectedFavoriteIDs.count
            state.favorites.removeAll { removedPaths.contains($0.path) }
            if removedPaths.isEmpty, attempted > 0 {
                state.actionErrorMessage = attempted == 1
                    ? L10n.Favorites.removeFailedOne
                    : L10n.Favorites.removeFailedMany
            } else if removedPaths.count < attempted {
                state.actionErrorMessage = L10n.Favorites.removePartial(removedPaths.count, attempted)
            }
            state.isSelecting = false
            state.selectedFavoriteIDs = []
            syncCache(state)
            return .none

        default:
            return reducePathDelegates(&state, action)
        }
    }
}
