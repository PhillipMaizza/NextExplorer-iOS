import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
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

    func cachedFavorites(_ state: State) -> @Sendable () -> (value: [Favorite], fetchedAt: Date)? {
        ListCache.reader(
            jsonCacheStore,
            Self.cacheNamespace,
            serverURL: state.serverURL,
            scope: state.cacheScope,
            as: [Favorite].self
        )
    }

    func load(_ state: inout State) -> Effect<Action> {
        let paint: Effect<Action>
        if !state.phase.hasLoaded, state.favorites.isEmpty {
            let cached = cachedFavorites(state)
            paint = .run { send in
                guard let cached = cached() else { return }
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

    func offlineAvailabilityEffect(_ state: inout State) -> Effect<Action> {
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
        state.favorites = IdentifiedArrayOf.firstWins(favorites.sorted { $0.position < $1.position })
        guard Set(state.favorites.map(\.path)) != searchedPaths else { return favoritesChanged(state) }
        return .concatenate(favoritesChanged(state), refreshSearch(state))
    }

    func refreshSearch(_ state: State) -> Effect<Action> {
        guard state.isSearching else { return .none }
        return .send(.search(.searchRetryTapped))
    }

    func favoritesChanged(_ state: State) -> Effect<Action> {
        let paths = state.favorites.map(\.path)
        guard paths != state.search.favoritePaths else { return .none }
        return .send(.search(.favoritesChanged(paths)))
    }
}
