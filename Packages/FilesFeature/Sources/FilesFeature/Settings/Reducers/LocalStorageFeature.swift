import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation
import ShareUploads

@Reducer
public struct LocalStorageFeature {
    public struct State: Equatable {
        var hasDownloads: Bool
        var downloadsSize: Int64
        var cacheSize: Int64
        var removeAllDownloadsPhase: ConfirmPhase
        var clearCachePhase: ConfirmPhase
        @Shared(.inMemory(DownloadAccountScope.sharedKey)) var downloadScope = ""
    }

    public enum Action: Equatable, Sendable {
        case appeared
        case removeAllDownloadsTapped
        case removeAllDownloadsCancelled
        case removeAllDownloadsConfirmed
        case removeAllDownloadsResponse
        case hasDownloadsResponse(Bool)
        case downloadsSizeResponse(Int64)
        case cacheSizeResponse(Int64)
        case clearCacheTapped
        case clearCacheCancelled
        case clearCacheConfirmed
        case clearCacheResponse
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case allDownloadsRemoved
        }
    }

    @Dependency(\.localDownloadStore) var localDownloadStore
    @Dependency(\.previewCacheStore) var previewCacheStore
    @Dependency(\.directoryCacheStore) var directoryCacheStore
    @Dependency(\.jsonCacheStore) var jsonCacheStore
    @Dependency(\.localThumbnailStore) var localThumbnailStore
    @Dependency(\.cacheScope) var cacheScope

    public init() {}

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
        return .run { send in
            let downloads = (try? localDownloadStore.list(downloadScope)) ?? []
            await send(.hasDownloadsResponse(!downloads.isEmpty))
            await send(.downloadsSizeResponse(downloads.reduce(0) { $0 + $1.size }))
            await send(.cacheSizeResponse(Self.cacheSizeBytes(
                scope: sizeScope, preview: previewCacheStore, directories: directoryCacheStore,
                lists: jsonCacheStore, uploadThumbnails: localThumbnailStore
            )))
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
            await send(.removeAllDownloadsResponse)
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

        case let .hasDownloadsResponse(hasDownloads):
            state.hasDownloads = hasDownloads
            return .none

        case let .downloadsSizeResponse(size):
            state.downloadsSize = size
            return .none

        case let .cacheSizeResponse(size):
            state.cacheSize = size
            return .none

        default:
            return reduceRemovals(&state, action)
        }
    }

    func reduceRemovals(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .removeAllDownloadsTapped:
            state.removeAllDownloadsPhase.ask()
            return .none

        case .removeAllDownloadsCancelled:
            state.removeAllDownloadsPhase.cancel()
            return .none

        case .removeAllDownloadsConfirmed:
            guard state.removeAllDownloadsPhase == .confirming else { return .none }
            state.removeAllDownloadsPhase = .running
            return removeAllDownloads(scope: state.downloadScope)

        case .removeAllDownloadsResponse:
            state.removeAllDownloadsPhase = .idle
            state.hasDownloads = false
            state.downloadsSize = 0
            return .send(.delegate(.allDownloadsRemoved))

        case .clearCacheTapped:
            state.clearCachePhase.ask()
            return .none

        case .clearCacheCancelled:
            state.clearCachePhase.cancel()
            return .none

        case .clearCacheConfirmed:
            guard state.clearCachePhase == .confirming else { return .none }
            state.clearCachePhase = .running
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

extension SettingsFeature.State {
    var storageContext: LocalStorageFeature.State {
        get {
            LocalStorageFeature.State(
                hasDownloads: hasDownloads,
                downloadsSize: downloadsSize,
                cacheSize: cacheSize,
                removeAllDownloadsPhase: removeAllDownloadsPhase,
                clearCachePhase: clearCachePhase
            )
        }
        set {
            hasDownloads = newValue.hasDownloads
            downloadsSize = newValue.downloadsSize
            cacheSize = newValue.cacheSize
            removeAllDownloadsPhase = newValue.removeAllDownloadsPhase
            clearCachePhase = newValue.clearCachePhase
        }
    }
}
