import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import ShareUploads

@Reducer
public struct LocalStorageFeature {
    @ObservableState
    public struct State: Equatable {
        var hasDownloads = true
        var downloadsSize: Int64 = 0
        var cacheSize: Int64 = 0
        var removeAllDownloadsPhase = ConfirmPhase.idle
        var clearCachePhase = ConfirmPhase.idle
        var downloadsEpoch = 0
        var cacheEpoch = 0
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case removeAllDownloadsButtonTapped
        case removeAllDownloadsCancelled
        case removeAllDownloadsConfirmed
        case removeAllDownloadsResponse(remaining: [LocalDownload]?)
        case hasDownloadsResponse(Bool, epoch: Int)
        case downloadsSizeResponse(Int64, epoch: Int)
        case cacheSizeResponse(Int64, epoch: Int)
        case clearCacheButtonTapped
        case clearCacheCancelled
        case clearCacheConfirmed
        case clearCacheResponse
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case allDownloadsRemoved
            case downloadsRemovalFailed
        }
    }

    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.previewCacheStore) var previewCacheStore
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    @Dependency(\.localThumbnailStore) var localThumbnailStore
    @Dependency(\.cacheScope) var cacheScope

    public var body: some ReducerOf<Self> {
        Reduce(reduceLocalStorage)
    }

    private func load(_ state: State) -> Effect<Action> {
        let localDownloadStore = localDownloadStore
        let downloadScope = state.downloadScope
        let previewCacheStore = previewCacheStore
        let directoryCacheStore = directoryCacheStore
        let jsonCacheStore = jsonCacheStore
        let localThumbnailStore = localThumbnailStore
        let sizeScope = cacheScope.current()
        let downloadsEpoch = state.downloadsEpoch
        let cacheEpoch = state.cacheEpoch
        return .run { send in
            let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
            await send(.hasDownloadsResponse(!downloads.isEmpty, epoch: downloadsEpoch))
            await send(.downloadsSizeResponse(downloads.reduce(0) { $0 + $1.size }, epoch: downloadsEpoch))
            await send(.cacheSizeResponse(Self.cacheSizeBytes(
                scope: sizeScope, preview: previewCacheStore, directories: directoryCacheStore,
                lists: jsonCacheStore, uploadThumbnails: localThumbnailStore
            ), epoch: cacheEpoch))
        }
    }

    static func cacheSizeBytes(
        scope: String,
        preview: PreviewCacheStore,
        directories: DirectoryCacheStore,
        lists: JSONCacheStore,
        uploadThumbnails: LocalThumbnailStore
    ) -> Int64 {
        CacheAccountScope.withPinned(scope) {
            preview.size(scope) + directories.totalSizeBytes() + lists.totalSizeBytes()
                + uploadThumbnails.totalSizeBytes()
        }
    }

    private func removeAllDownloads(scope downloadScope: String) -> Effect<Action> {
        let localDownloadStore = localDownloadStore
        return .run { send in
            let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
            for download in downloads {
                try? localDownloadStore.delete(download.url)
            }
            await send(.removeAllDownloadsResponse(remaining: try? localDownloadStore.list(downloadScope)))
        }
    }

    private func clearCache() -> Effect<Action> {
        let caches = RebuildableCaches.fromDependencies
        let scope = cacheScope.current()
        return .run { send in
            caches.clearAccount(scope)
            await send(.clearCacheResponse)
        }
    }

    func reduceLocalStorage(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .appeared:
            return load(state)

        case let .hasDownloadsResponse(hasDownloads, epoch) where epoch == state.downloadsEpoch:
            state.hasDownloads = hasDownloads
            return .none

        case let .downloadsSizeResponse(size, epoch) where epoch == state.downloadsEpoch:
            state.downloadsSize = size
            return .none

        case let .cacheSizeResponse(size, epoch) where epoch == state.cacheEpoch:
            state.cacheSize = size
            return .none

        case .hasDownloadsResponse, .downloadsSizeResponse, .cacheSizeResponse:
            return .none

        default:
            return reduceRemovals(&state, action)
        }
    }

    func reduceRemovals(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .removeAllDownloadsButtonTapped:
            state.removeAllDownloadsPhase.ask()
            return .none

        case .removeAllDownloadsCancelled:
            state.removeAllDownloadsPhase.cancel()
            return .none

        case .removeAllDownloadsConfirmed:
            guard state.removeAllDownloadsPhase == .confirming else { return .none }
            state.removeAllDownloadsPhase = .running
            state.downloadsEpoch += 1
            return removeAllDownloads(scope: state.downloadScope)

        case let .removeAllDownloadsResponse(remaining):
            state.removeAllDownloadsPhase = .idle
            guard let remaining else { return .send(.delegate(.downloadsRemovalFailed)) }
            state.hasDownloads = !remaining.isEmpty
            state.downloadsSize = remaining.reduce(0) { $0 + $1.size }
            return .send(.delegate(remaining.isEmpty ? .allDownloadsRemoved : .downloadsRemovalFailed))

        case .clearCacheButtonTapped:
            state.clearCachePhase.ask()
            return .none

        case .clearCacheCancelled:
            state.clearCachePhase.cancel()
            return .none

        case .clearCacheConfirmed:
            guard state.clearCachePhase == .confirming else { return .none }
            state.clearCachePhase = .running
            state.cacheEpoch += 1
            return clearCache()

        case .clearCacheResponse:
            state.clearCachePhase = .idle
            state.cacheSize = 0
            return .none

        case .appeared, .hasDownloadsResponse, .downloadsSizeResponse, .cacheSizeResponse, .delegate:
            return .none
        }
    }
}
