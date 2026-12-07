import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

extension FavoritesFeature {
    func failLoad(_ state: inout State, _ error: FilesClientError) -> Effect<Action> {
        if state.favorites.isEmpty {
            state.phase = .failure(error)
        } else {
            state.phase = .loaded
            state.actionErrorMessage = error.userMessage
        }
        return .none
    }

    func load(_ state: inout State) -> Effect<Action> {
        let paint: Effect<Action>
        if !state.phase.hasLoaded, state.favorites.isEmpty {
            let jsonCacheStore = jsonCacheStore
            let serverURL = state.serverURL
            let cacheScope = state.cacheScope
            paint = .run { send in
                guard let cached = ListCache.load(
                    jsonCacheStore,
                    Self.cacheNamespace,
                    serverURL: serverURL,
                    scope: cacheScope,
                    as: [Favorite].self
                ) else { return }
                await send(.cachedFavoritesPainted(cached.value))
            }
        } else {
            paint = .none
        }
        state.phase = .loading
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .merge(
            paint,
            .run { send in
                try await send(.favoritesResponse(apiResult { try await filesClient.favorites(serverURL) }))
            }
        )
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    func offlineRemoval(of favorites: [Favorite], state: State) -> OfflineRemovalRequest? {
        let roots = offlineFileStore.pinned(to: state.cacheScope).pinnedRoots()
        return .removing(
            favorites.map { (path: $0.path, name: $0.displayName) },
            pinnedPaths: Set(favorites.filter { state.offlinePinnedFavoriteIDs.contains($0.id) }.map(\.path)),
            coveringRoot: { roots.coveringRoot(of: $0)?.path }
        )
    }

    func computeOfflineAvailability(_ state: inout State) -> Effect<Action> {
        let favorites = state.favorites
        guard !favorites.isEmpty else {
            state.offlineFavoriteIDs = []
            state.offlinePinnedFavoriteIDs = []
            return .none
        }
        let offlineFileStore = offlineFileStore.pinned(to: state.cacheScope)
        return .run { send in
            let (all, pinned) = await Task.detached(priority: .utility) { () -> (Set<Favorite.ID>, Set<Favorite.ID>) in
                let pinnedDirectories = offlineFileStore.pinnedRoots().filter(\.isDirectory)
                var all = Set<Favorite.ID>()
                var pinned = Set<Favorite.ID>()
                for favorite in favorites {
                    if pinnedDirectories.contains(where: { $0.path == favorite.path }) {
                        pinned.insert(favorite.id)
                        all.insert(favorite.id)
                    } else if pinnedDirectories.keeps(favorite.path) {
                        all.insert(favorite.id)
                    }
                }
                return (all, pinned)
            }.value
            await send(.offlineAvailabilityComputed(all: all, pinned: pinned))
        }
        .cancellable(id: CancelID.offlineAvailability, cancelInFlight: true)
    }

    func pushFolder(_ path: String, title: String, in state: inout State) {
        state.forwardStack = []
        state.path.append(BrowseFeature.State(serverURL: state.serverURL, directoryPath: path, title: title))
    }

    func replaceFavorites(_ favorites: [Favorite], in state: inout State) -> Effect<Action> {
        let searchedPaths = Set(state.favorites.map(\.path))
        state.favorites = IdentifiedArray(
            favorites.sorted { $0.position < $1.position },
            id: \.id,
            uniquingIDsWith: { first, _ in first }
        )
        guard Set(state.favorites.map(\.path)) != searchedPaths else { return .none }
        return refreshSearch(&state)
    }

    func refreshSearch(_ state: inout State) -> Effect<Action> {
        guard SearchTerm(state.searchQuery).isSearchable else { return .none }
        return favoriteSearch(&state, isDebounced: false)
    }
}
