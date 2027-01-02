import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

extension FavoritesFeature.State {
    func isRemoving(_ id: Favorite.ID) -> Bool {
        removingIDs.contains(id) || (bulkRemovePhase.isRunning && selectedFavoriteIDs.contains(id))
    }
}

extension FavoritesFeature {
    func syncCache(_ state: State) {
        ListCache.save(
            jsonCacheStore,
            Self.cacheNamespace,
            serverURL: state.serverURL,
            scope: state.cacheScope,
            value: Array(state.favorites)
        )
    }

    func announceRemoval(of paths: [String], in state: State) -> Effect<Action> {
        guard !paths.isEmpty else { return .none }
        let isShown = state.inspector.infoItem.map { paths.contains($0.id) } ?? false
        return .merge(
            .send(.delegate(.tab(.favoritesRemoved(paths: paths)))),
            isShown ? .send(.inspector(.infoDismissed)) : .none
        )
    }

    func confirmBulkRemove(_ state: inout State) -> Effect<Action> {
        state.bulkRemovePhase = .idle
        let targets = state.favorites.filter { state.selectedFavoriteIDs.contains($0.id) }
        guard !targets.isEmpty else { return .none }
        state.bulkRemovePhase = .running
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            var removedPaths: [String] = []
            for favorite in targets where await (try? filesClient.removeFavorite(serverURL, favorite.path)) != nil {
                removedPaths.append(favorite.path)
            }
            await send(
                .bulkRemoveResponse(removedPaths: removedPaths, attempted: targets.count),
                animation: DSMotion.listDiff
            )
        }
    }
}
