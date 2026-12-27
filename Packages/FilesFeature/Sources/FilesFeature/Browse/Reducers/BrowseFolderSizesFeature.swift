import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization

@Reducer
public struct BrowseFolderSizesFeature {
    public struct State: Equatable, Sendable {
        var folderSizeMode: FolderSizeMode
        var folderSizes: [FileItem.ID: Int64] = [:]
        var excludedFolderSizeIDs: Set<FileItem.ID> = []
        var refusedFolderSizeRefreshIDs: Set<FileItem.ID> = []
        var refreshingFolderSizeIDs: Set<FileItem.ID> = []
        let serverURL: URL
        let cacheScope: String
        let directoryPath: String

        init(serverURL: URL, cacheScope: String, directoryPath: String) {
            self.serverURL = serverURL
            self.cacheScope = cacheScope
            self.directoryPath = directoryPath
            @Dependency(\.jsonCacheStore) var jsonCacheStore
            folderSizeMode = ListCache.load(
                jsonCacheStore, BrowseFeature.folderSizeModeCacheNamespace, serverURL: serverURL, scope: cacheScope,
                as: FolderSizeMode.self
            )?.value ?? .off
        }
    }

    public struct Listing: Equatable, Sendable {
        let folderIDs: [FileItem.ID]
        let isLoaded: Bool
    }

    public enum Action: Equatable, Sendable {
        case listingLoaded(Listing)
        case modeAdopted(FolderSizeMode, Listing)
        case load(attempt: Int, Listing)
        case refreshRequested(FileItem.ID, Listing)
        case folderSizesResponse(attempt: Int, [FileItem.ID: FolderSize])
        case folderSizesDue(attempt: Int)
        case folderSizeRefreshResponse(FileItem.ID, Result<FolderSize, FilesClientError>)
        case folderSizesUnavailable
        case folderSizesFailed
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case refreshFailed(String)
            case listingWanted(attempt: Int)
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    @Dependency(\.jsonCacheStore) var jsonCacheStore

    init() {}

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
        let save: Effect<Action> = .run { _ in
            ListCache.save(
                jsonCacheStore,
                BrowseFeature.folderSizeModeCacheNamespace,
                serverURL: serverURL,
                scope: cacheScope,
                value: mode
            )
        }
        return mode == .off ? .merge(.cancel(id: state.cancelID), save) : save
    }

    /// Reads the indexed size of the folders in the listing (the first 500). Sizes only add to the
    /// rows, so a failed read leaves them as they were; a 404 means the server turned the feature off.
    func load(_ state: State, attempt: Int, _ listing: Listing) -> Effect<Action> {
        guard state.loads(listing) else { return .none }
        let paths = listing.folderIDs
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            do {
                let sizes = try await filesClient.folderSizes(serverURL, paths)
                guard !Task.isCancelled else { return }
                await send(.folderSizesResponse(attempt: attempt, sizes))
            } catch let error as FilesClientError where error.isNotFound {
                await send(.folderSizesUnavailable)
            } catch {
                await send(.folderSizesFailed)
            }
        }
        .cancellable(id: state.cancelID, cancelInFlight: true)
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
        case let .listingLoaded(listing):
            state.refusedFolderSizeRefreshIDs = []
            return load(state, attempt: 0, listing)

        case let .modeAdopted(mode, listing):
            return .merge(remember(mode, state: &state), load(state, attempt: 0, listing))

        case let .load(attempt, listing):
            return load(state, attempt: attempt, listing)

        case let .folderSizesResponse(attempt, sizes):
            return apply(&state, attempt: attempt, sizes: sizes)

        case let .folderSizesDue(attempt):
            return .send(.delegate(.listingWanted(attempt: attempt)))

        case .folderSizesUnavailable:
            return remember(.off, state: &state)

        case .folderSizesFailed:
            state.refreshingFolderSizeIDs = []
            return .none

        case let .refreshRequested(id, listing):
            guard state.folderSizeMode != .off, listing.folderIDs.contains(id),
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
            return .send(.delegate(.listingWanted(attempt: 0)))

        case let .folderSizeRefreshResponse(id, .failure(error)):
            state.refreshingFolderSizeIDs.remove(id)
            if error.isBadRequest {
                state.refusedFolderSizeRefreshIDs.insert(id)
            }
            return .send(.delegate(.refreshFailed(error.message(titled: L10n.Error.refreshFailed))))

        case .delegate:
            return .none
        }
    }
}

extension BrowseFolderSizesFeature.State {
    func loads(_ listing: BrowseFolderSizesFeature.Listing) -> Bool {
        folderSizeMode != .off && listing.isLoaded && !listing.folderIDs.isEmpty
    }

    func acceptsListing(_ listing: BrowseFolderSizesFeature.Listing) -> Bool {
        loads(listing) || !refusedFolderSizeRefreshIDs.isEmpty
    }

    var cancelID: BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: .folderSizes)
    }
}
