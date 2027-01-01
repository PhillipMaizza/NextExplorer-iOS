import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
public struct BrowseFolderSizesFeature {
    public struct State: Equatable {
        var folderSizeMode: FolderSizeMode = .off
        var folderSizes: [FileItem.ID: Int64] = [:]
        var excludedFolderSizeIDs: Set<FileItem.ID> = []
        var refusedFolderSizeRefreshIDs: Set<FileItem.ID> = []
        var refreshingFolderSizeIDs: Set<FileItem.ID> = []
        var serverURL: URL
        var cacheScope: String
        var directoryPath: String
        var items: IdentifiedArrayOf<FileItem>
        var phase: DataPhase
    }

    public enum Action: Equatable, Sendable {
        case folderSizesResponse(attempt: Int, [FileItem.ID: FolderSize])
        case folderSizesDue(attempt: Int)
        case folderSizeRefreshTapped(FileItem.ID)
        case folderSizeRefreshResponse(FileItem.ID, Result<FolderSize, FilesClientError>)
        case folderSizesUnavailable
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case refreshFailed(String)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.jsonCacheStore) var jsonCacheStore

    public init() {}

    /// The waits between reads of a size the server is still working on (a copied folder, a rescan):
    /// a bounded backoff on the folders in view, so a large tree is never polled for long.
    static let retryDelays: [Duration] = [.seconds(2), .seconds(4), .seconds(8), .seconds(15), .seconds(15)]

    public var body: some ReducerOf<Self> {
        Reduce(reduceFolderSizes)
    }

    /// Keeps the server's folder size mode for the folders pushed later, which never ask for it.
    /// Turning it off also drops every figure on screen.
    func remember(_ mode: FolderSizeMode, state: inout State) -> Effect<Action> {
        state.folderSizeMode = mode
        if mode == .off {
            state.folderSizes = [:]
            state.refreshingFolderSizeIDs = []
            state.excludedFolderSizeIDs = []
            state.refusedFolderSizeRefreshIDs = []
        }
        let jsonCacheStore = jsonCacheStore
        let serverURL = state.serverURL
        let cacheScope = state.cacheScope
        return .run { _ in
            ListCache.save(
                jsonCacheStore,
                BrowseFeature.folderSizeModeCacheNamespace,
                serverURL: serverURL,
                scope: cacheScope,
                value: mode
            )
        }
    }

    /// Reads the indexed size of the folders in the listing (the first 500). Sizes only add to the
    /// rows, so a failed read leaves them as they were; a 404 means the server turned the feature off.
    func load(_ state: State, attempt: Int = 0) -> Effect<Action> {
        guard state.folderSizeMode != .off, state.phase == .loaded else { return .none }
        let paths = state.items.filter(\.isDirectory).map(\.id)
        guard !paths.isEmpty else { return .none }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            do {
                let sizes = try await filesClient.folderSizes(serverURL, paths)
                guard !Task.isCancelled else { return }
                await send(.folderSizesResponse(attempt: attempt, sizes))
            } catch let error as FilesClientError where error.isNotFound {
                await send(.folderSizesUnavailable)
            } catch {}
        }
        .cancellable(id: state.cancelID, cancelInFlight: true)
    }

    func listingLoaded(_ state: inout State) -> Effect<Action> {
        state.refusedFolderSizeRefreshIDs = []
        return load(state)
    }

    private func apply(_ state: inout State, attempt: Int, sizes: [FileItem.ID: FolderSize]) -> Effect<Action> {
        for (id, entry) in sizes {
            state.folderSizes[id] = entry.shownBytes
            if entry.isExcluded {
                state.excludedFolderSizeIDs.insert(id)
            } else {
                state.excludedFolderSizeIDs.remove(id)
            }
        }
        let isSettling = sizes.values.contains(where: \.isDirty) || !state.refreshingFolderSizeIDs.isEmpty
        guard isSettling, attempt < Self.retryDelays.count else {
            state.refreshingFolderSizeIDs = []
            return .none
        }
        let delay = Self.retryDelays[attempt]
        let clock = clock
        return .run { send in
            try await clock.sleep(for: delay)
            await send(.folderSizesDue(attempt: attempt + 1))
        }
        .cancellable(id: state.cancelID, cancelInFlight: true)
    }

    func reduceFolderSizes(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .folderSizesResponse(attempt, sizes):
            return apply(&state, attempt: attempt, sizes: sizes)

        case let .folderSizesDue(attempt):
            return load(state, attempt: attempt)

        case .folderSizesUnavailable:
            return remember(.off, state: &state)

        case let .folderSizeRefreshTapped(id):
            guard state.folderSizeMode != .off, state.items[id: id]?.isDirectory == true,
                  state.refreshingFolderSizeIDs.insert(id).inserted
            else { return .none }
            let serverURL = state.serverURL
            let filesClient = filesClient
            return .run { send in
                try await send(.folderSizeRefreshResponse(id, apiResult {
                    try await filesClient.refreshFolderSize(serverURL, id)
                }))
            }

        case .folderSizeRefreshResponse(_, .success):
            return load(state)

        case let .folderSizeRefreshResponse(id, .failure(error)):
            state.refreshingFolderSizeIDs.remove(id)
            if error.isBadRequest {
                state.refusedFolderSizeRefreshIDs.insert(id)
            }
            return .send(.delegate(.refreshFailed(error.userMessage)))

        case .delegate:
            return .none
        }
    }
}

extension BrowseFolderSizesFeature.State {
    var cancelID: BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: .folderSizes)
    }
}

extension BrowseFeature.State {
    var folderSizesContext: BrowseFolderSizesFeature.State {
        get {
            BrowseFolderSizesFeature.State(
                folderSizeMode: folderSizeMode,
                folderSizes: folderSizes,
                excludedFolderSizeIDs: excludedFolderSizeIDs,
                refusedFolderSizeRefreshIDs: refusedFolderSizeRefreshIDs,
                refreshingFolderSizeIDs: refreshingFolderSizeIDs,
                serverURL: serverURL,
                cacheScope: cacheScope,
                directoryPath: directoryPath,
                items: items,
                phase: phase
            )
        }
        set {
            folderSizeMode = newValue.folderSizeMode
            folderSizes = newValue.folderSizes
            excludedFolderSizeIDs = newValue.excludedFolderSizeIDs
            refusedFolderSizeRefreshIDs = newValue.refusedFolderSizeRefreshIDs
            refreshingFolderSizeIDs = newValue.refreshingFolderSizeIDs
        }
    }
}
