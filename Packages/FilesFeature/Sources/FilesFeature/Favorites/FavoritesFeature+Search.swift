import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

extension FavoritesFeature {
    func favoriteSearch(_ state: inout State, isDebounced: Bool = true) -> Effect<Action> {
        let term = SearchTerm(state.searchQuery)
        let query = term.text
        guard term.isSearchable else {
            state.fileSearchResults = nil
            state.selectedSearchCategories = []
            state.searchPhase = .idle
            return .cancel(id: CancelID.search)
        }
        let favoritePaths = state.favorites.map(\.path)
        guard !favoritePaths.isEmpty else {
            state.fileSearchResults = []
            state.searchPhase = .loaded
            return .cancel(id: CancelID.search)
        }
        state.searchPhase = .loading
        let search = FavoriteSearch(
            paths: favoritePaths,
            term: term,
            serverURL: state.serverURL,
            filesClient: filesClient,
            directoryCacheStore: directoryCacheStore.bound(to: state.cacheScope),
            offlineFileStore: offlineFileStore.pinned(to: state.cacheScope)
        )
        let clock = clock
        return .run { send in
            if isDebounced {
                try await clock.sleep(for: FilesClient.searchDebounce)
            }
            if let response = try await search.response() {
                await send(response)
            }
        }
        .cancellable(id: CancelID.search, cancelInFlight: true)
    }

    struct FavoriteSearch: Sendable {
        let paths: [String]
        let term: SearchTerm
        let serverURL: URL
        let filesClient: FilesClient
        let directoryCacheStore: DirectoryCacheStore
        let offlineFileStore: OfflineFileStore

        func response() async throws -> Action? {
            let query = term.text
            let outcomes = try await FavoritesFeature.searchEveryFavorite(
                paths,
                serverURL: serverURL,
                query: query,
                filesClient: filesClient
            )
            let hits = outcomes.compactMap { try? $0.get() }.flatMap { $0 }
            let firstFailure = outcomes.compactMap { outcome -> FilesClientError? in
                if case let .failure(error) = outcome {
                    return error
                }
                return nil
            }.first
            if hits.isEmpty, firstFailure == .offline {
                return await keptResponse()
            }
            if hits.isEmpty, let firstFailure {
                return .fileSearchResponse(.failure(firstFailure), term: query)
            }
            return .fileSearchResponse(.success(hits), term: query)
        }

        private func keptResponse() async -> Action? {
            let term = term
            let paths = paths
            let serverURL = serverURL
            let directoryCacheStore = directoryCacheStore
            let offlineFileStore = offlineFileStore
            let read = Task.detached(priority: .userInitiated) {
                FavoritesFeature.keptMatches(
                    under: paths,
                    term: term,
                    serverURL: serverURL,
                    directoryCacheStore: directoryCacheStore,
                    offlineFileStore: offlineFileStore
                )
            }
            let kept = await withTaskCancellationHandler { await read.value } onCancel: { read.cancel() }
            guard !Task.isCancelled else { return nil }
            return kept.matches.isEmpty && !kept.heldItems
                ? .fileSearchResponse(.failure(.offline), term: term.text)
                : .fileSearchResponse(.success(kept.matches), term: term.text)
        }
    }

    static func searchEveryFavorite(
        _ paths: [String],
        serverURL: URL,
        query: String,
        filesClient: FilesClient
    ) async throws -> [Result<[SearchResultItem], FilesClientError>] {
        try await withThrowingTaskGroup(of: Result<[SearchResultItem], FilesClientError>.self) { group in
            for path in paths {
                group.addTask {
                    try await apiResult {
                        try await filesClient.search(serverURL, path, query, Constants.searchLimit).items
                    }
                }
            }
            var outcomes: [Result<[SearchResultItem], FilesClientError>] = []
            for try await outcome in group {
                outcomes.append(outcome)
            }
            return outcomes
        }
    }

    static func keptMatches(
        under paths: [String],
        term: SearchTerm,
        serverURL: URL,
        directoryCacheStore: DirectoryCacheStore,
        offlineFileStore: OfflineFileStore
    ) -> (matches: [SearchResultItem], heldItems: Bool) {
        var heldItems = false
        let matches = paths.flatMap { path -> [SearchResultItem] in
            let items = BrowseFeature.savedAndKeptItems(
                under: path,
                serverURL: serverURL,
                directoryCacheStore: directoryCacheStore,
                offlineFileStore: offlineFileStore
            )
            heldItems = heldItems || !items.isEmpty
            return BrowseFeature.searchMatches(items, term: term, below: path)
        }
        return (matches, heldItems)
    }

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
