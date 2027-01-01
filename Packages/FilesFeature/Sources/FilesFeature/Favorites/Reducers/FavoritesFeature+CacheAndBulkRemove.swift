import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import Localization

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

    func confirmBulkRemove(_ state: inout State) -> Effect<Action> {
        state.bulkRemovePhase = .idle
        let targets = state.favorites.filter { state.selectedFavoriteIDs.contains($0.id) }
        guard !targets.isEmpty else { return .none }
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
