import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Foundation
import Localization

extension FavoritesFeature {
    func reduceFavorites(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .tableSelectionChanged, .infoSelectionButtonTapped, .infoButtonTapped, .infoDismissed,
             .closeInspectorRequested,
             .infoMetadataResponse,
             .infoUsageResponse, .infoPermissionsRequested, .infoPermissionsLoaded:
            return reduceInfo(&state, action)

        case .sharedLinksRequested, .sharedLinksLoaded, .infoShareButtonTapped:
            return reduceSharing(&state, action)

        case .onAppear:
            let availability = offlineAvailabilityEffect(&state)
            guard state.phase.shouldLoadOnAppear else { return availability }
            return .merge(load(&state), availability)

        case .failureDetailsButtonTapped:
            state.failureDetails.toggle()
            return .none

        case .refreshButtonTapped:
            return .merge(load(&state), refreshSearch(state))

        case let .offlineRunPhaseChanged(phase):
            return phase == .completed ? .send(.offlineAvailabilityRequested) : .none

        case .offlineAvailabilityRequested:
            return offlineAvailabilityEffect(&state)

        case let .offlineAvailabilityComputed(all, pinned):
            state.offlineFavoriteIDs = all
            state.offlinePinnedFavoriteIDs = pinned
            return .none

        case .offlineRemovalCancelled:
            state.offlineRemoval = nil
            return .none

        default:
            return reduceOfflineRemovalConfirmedAndBulkOfflineTapped(&state, action)
        }
    }

    func reduceOfflineRemovalConfirmedAndBulkOfflineTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .offlineRemovalConfirmed:
            guard let request = state.offlineRemoval else { return .none }
            state.offlineRemoval = nil
            let removed = state.favorites.filter { request.paths.contains($0.path) }.map(\.id)
            state.offlineFavoriteIDs.subtract(removed)
            state.offlinePinnedFavoriteIDs.subtract(removed)
            let below = state.favorites.filter { favorite in
                !state.offlinePinnedFavoriteIDs.contains(favorite.id)
                    && request.paths.contains { favorite.path.hasPrefix($0 + "/") }
            }
            state.offlineFavoriteIDs.subtract(below.map(\.id))
            return .merge(request.paths.map { .send(.delegate(.offlineUnpinRequested(path: $0))) })

        case .bulkOfflineButtonTapped:
            let selected = state.favorites.filter { state.selectedFavoriteIDs.contains($0.id) }
            guard !selected.isEmpty else { return .none }
            state.isSelecting = false
            state.selectedFavoriteIDs = []
            let toPin = selected.filter { !state.offlineFavoriteIDs.contains($0.id) }
            if !toPin.isEmpty {
                state.offlineFavoriteIDs.formUnion(toPin.map(\.id))
                state.offlinePinnedFavoriteIDs.formUnion(toPin.map(\.id))
                return .send(.delegate(.offlinePinRequested(toPin.map(\.folderItem))))
            }
            state.offlineRemoval = offlineRemoval(of: Array(selected), state: state)
            return .none

        case let .offlineToggleButtonTapped(favorite):
            if state.offlineFavoriteIDs.contains(favorite.id) {
                state.offlineRemoval = offlineRemoval(of: [favorite], state: state)
                return .none
            }
            state.offlinePinnedFavoriteIDs.insert(favorite.id)
            state.offlineFavoriteIDs.insert(favorite.id)
            return .send(.delegate(.offlinePinRequested([favorite.folderItem])))

        case let .launchFolderToggleButtonTapped(path):
            return .send(.delegate(.launchFolderToggleRequested(path: path)))

        default:
            return reduceFavoritesResponse(&state, action)
        }
    }

    func reduceFavoritesResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .favoritesResponse(.success(favorites)):
            state.phase = .loaded
            state.dataSource = .live
            let search = replaceFavorites(favorites, in: &state)
            syncCache(state)
            return .merge(search, offlineAvailabilityEffect(&state))

        case let .favoritesResponse(.failure(error)):
            guard error == .offline else { return failLoad(&state, error) }
            let readCached = cachedFavorites(state)
            return .run { send in
                let cached = readCached()
                await send(.offlineFavoritesResolved(
                    cached: cached?.value,
                    fetchedAt: cached?.fetchedAt,
                    error: error
                ))
            }
            .cancellable(id: CancelID.load)

        case let .offlineFavoritesResolved(cached, fetchedAt, error):
            guard let cached, let fetchedAt else { return failLoad(&state, error) }
            state.phase = .loaded
            state.dataSource = .cached(fetchedAt: fetchedAt)
            return .merge(replaceFavorites(cached, in: &state), offlineAvailabilityEffect(&state))

        case let .cachedFavoritesPainted(cached):
            guard state.phase == .loading, state.favorites.isEmpty else { return .none }
            return replaceFavorites(cached, in: &state)

        default:
            return reduceRowTappedAndRemoveTapped(&state, action)
        }
    }

    func reduceRowTappedAndRemoveTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .rowButtonTapped(favorite):
            return .send(.stack(.folderPushed(path: favorite.path, title: favorite.displayName)))

        case let .removeButtonTapped(favorite):
            guard state.removingIDs.insert(favorite.id).inserted else { return .none }
            state.actionErrorMessage = nil
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.removeResponse(favorite.id, apiResult {
                    try await filesClient.removeFavorite(serverURL, favorite.path)
                    return true
                }), animation: DSMotion.listDiff)
            }
            .cancellable(id: CancelID.remove(favorite.id))

        case let .removeResponse(id, .success):
            state.removingIDs.remove(id)
            let removedPath = state.favorites[id: id]?.path
            state.favorites.remove(id: id)
            syncCache(state)
            guard let removedPath, removedPath == state.infoItem?.id else { return favoritesChanged(state) }
            return .merge(favoritesChanged(state), closeInfo(&state))

        case let .removeResponse(id, .failure(error)):
            state.removingIDs.remove(id)
            state.actionErrorMessage = error.message(titled: L10n.Error.favoriteFailed)
            return .none

        case let .editButtonTapped(favorite):
            state.editSheet = FavoriteEditFeature.State(serverURL: state.serverURL, favorite: favorite)
            return .none

        case let .editSheet(.presented(.delegate(.updated(favorite)))):
            state.favorites[id: favorite.id] = favorite
            state.editSheet = nil
            return .merge(favoritesChanged(state), .send(.delegate(.favoritesChanged)))

        case .editSheet, .shareLink:
            return .none

        default:
            return reduceFavoritesMovedAndReorderResponse(&state, action)
        }
    }

    func reduceFavoritesMovedAndReorderResponse(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .favoritesMoved(source, destination):
            guard state.canReorder else { return .none }
            var items = Array(state.favorites)
            items.move(fromOffsets: source, toOffset: destination)
            state.favorites = IdentifiedArrayOf.firstWins(items)
            state.actionErrorMessage = nil
            let orderedIDs = items.map(\.id)
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .merge(
                favoritesChanged(state),
                .run { send in
                    try await send(.reorderResponse(apiResult {
                        try await filesClient.reorderFavorites(serverURL, orderedIDs)
                    }))
                }
                .cancellable(id: CancelID.reorder, cancelInFlight: true)
            )

        case let .reorderResponse(.success(favorites)):
            let search = replaceFavorites(favorites, in: &state)
            syncCache(state)
            return .merge(search, .send(.delegate(.favoritesChanged)))

        case .reorderResponse(.failure):
            state.actionErrorMessage = L10n.Favorites.reorderFailed
            return load(&state)

        case let .search(.delegate(.failed(message))):
            state.actionErrorMessage = message
            return .none

        case .search(.searchQueryChanged):
            state.selectedFavoriteIDs.formIntersection(state.visibleFavoriteIDs)
            return .none

        case .search:
            return .none

        default:
            return reduceSearchResultTappedAndSearchResultEnclosingFolderTapped(&state, action)
        }
    }
}
