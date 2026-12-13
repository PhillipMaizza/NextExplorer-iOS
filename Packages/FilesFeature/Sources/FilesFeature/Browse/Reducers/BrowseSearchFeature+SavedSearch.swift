import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation

extension BrowseSearchFeature {
    /// Reads the listings saved on the device below the search's folder, once, when a search needs
    /// them: a term too short for the server, or a server that cannot be reached. Saved listings
    /// are a fallback only: a reachable server's answer, or its real error, always
    /// wins over them.
    func loadSavedSearchItemsIfNeeded(_ state: State) -> Effect<Action> {
        guard state.mayAnswerFromSavedListings, state.searchSavedItems == nil else { return .none }
        let directoryCacheStore = directoryCacheStore.bound(to: state.cacheScope)
        let offlineFileStore = offlineFileStore.pinned(to: state.cacheScope)
        let serverURL = state.serverURL
        let base = state.searchBasePath
        return .run { send in
            let read = Task.detached(priority: .userInitiated) {
                SavedSearch.savedAndKeptItems(
                    under: base,
                    serverURL: serverURL,
                    directoryCacheStore: directoryCacheStore,
                    offlineFileStore: offlineFileStore
                )
            }
            // A search that ends or moves stops the read too, not just its answer.
            let items = await withTaskCancellationHandler { await read.value } onCancel: { read.cancel() }
            guard !Task.isCancelled else { return }
            await send(.searchSavedItemsLoaded(items))
        }
        .cancellable(id: state.cancelID(.searchSavedItems), cancelInFlight: true)
    }

    /// The saved listings arrived: they join the instant matches while those are what is shown.
    func savedSearchItemsLoaded(_ items: [FileItem], state: inout State) {
        state.searchSavedItems = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        listingChanged(&state)
    }
}
