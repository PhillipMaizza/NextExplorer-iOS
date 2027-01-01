import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
struct MediaSourcesFeature {
    @ObservableState
    struct State: Equatable {
        var sources: MediaSources?
    }

    struct Lookup {
        let item: FileItem
        let serverURL: URL
        let shouldPreferOffline: Bool
    }

    @CasePathable
    enum Action {
        case lookupRequested(Lookup)
        case sourcesFound(MediaSources)
    }

    @Dependency(\.offlineFileStore) private var offlineFileStore

    var body: some Reducer<State, Action> {
        Reduce(update)
    }

    private func update(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case let .lookupRequested(lookup):
            let store = offlineFileStore
            return .run { send in
                let sources = await Task.detached(priority: .userInitiated) {
                    MediaSources(
                        item: lookup.item, serverURL: lookup.serverURL, shouldPreferOffline: lookup.shouldPreferOffline,
                        store: store
                    )
                }.value
                guard !Task.isCancelled else { return }
                await send(.sourcesFound(sources))
            }

        case let .sourcesFound(sources):
            state.sources = sources
            return .none
        }
    }
}

struct MediaSources: Equatable {
    let playback: URL?
    let offlineFallback: URL?

    init(item: FileItem, serverURL: URL, shouldPreferOffline: Bool, store: OfflineFileStore) {
        let complete = store.localURL(item)
        if shouldPreferOffline, let complete {
            playback = complete
        } else {
            playback = FilesClient.previewURL(serverURL: serverURL, item: item)
        }
        offlineFallback = complete == nil ? store.localURLIgnoringStaleness(item) : nil
    }
}
