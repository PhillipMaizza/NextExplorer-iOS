import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation
import Localization

/// The "Download Files for Offline Use" chooser: navigates the same `GET /api/browse` tree as
/// Browse, but shows files as well as folders and lets the user multi select any mix of them. A
/// selected folder is pinned whole; its recursive size (`GET /api/metadata`, the `directory.totalSize`
/// sum of every file under it) is folded into the running estimate so the user sees roughly how much
/// they are about to download before confirming. Confirm hands the chosen roots back to Settings,
/// which forwards them to the `OfflineDownloadsFeature` engine.
@Reducer
public struct OfflineSelectionFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var directoryPath: String
        var navigationHistory: [String] = []
        public var items: IdentifiedArrayOf<FileItem> = []
        var phase: DataPhase = .idle
        /// Selected roots (files or folders), keyed by `FileItem.id`, across every folder the user
        /// has drilled through.
        var selection: [String: FileItem] = [:]
        /// Folder sizes: the size index for listed folders, then the metadata directory summary once
        /// selected. Files use `item.size`. Never `GET /api/usage`: that reports the whole volume.
        var folderSizes: [String: Int64] = [:]
        /// Folders whose size is still being fetched, so the estimate can show "calculating".
        var estimatingPaths: Set<String> = []
        /// Files already downloaded for offline use in the current folder. Shown pre-checked and
        /// dimmed, not selectable, and never re downloaded.
        var alreadyOfflineIDs: Set<String> = []
        var locations: [FileItem] = []
        var searchQuery = ""

        init(serverURL: URL, startingAt path: String = "") {
            self.serverURL = serverURL
            directoryPath = path
        }

        var shownItems: IdentifiedArrayOf<FileItem> {
            let query = searchQuery.trimmed
            return query.isEmpty ? items : items.filter { $0.name.localizedStandardContains(query) }
        }

        var canNavigateBack: Bool {
            !navigationHistory.isEmpty
        }

        var activeLocation: String? {
            locations.map(\.id).first { $0 == directoryPath || directoryPath.hasPrefix("\($0)/") }
        }

        var canConfirm: Bool {
            !selection.isEmpty
        }

        var isEstimating: Bool {
            !estimatingPaths.isEmpty
        }

        /// Total bytes the current selection would download: each selected folder's recursive size
        /// (0 until its size lands) plus each selected file's own size.
        var estimatedBytes: Int64 {
            let folders = selection.values.filter(\.isDirectory).map { $0.id + "/" }
            return selection.values.reduce(Int64(0)) { total, item in
                guard !folders.contains(where: item.id.hasPrefix) else { return total }
                return item.isDirectory ? total + (folderSizes[item.id] ?? 0) : total + item.size
            }
        }

        @MainActor var estimateText: String {
            let size = FileSizeFormat.string(estimatedBytes)
            if isEstimating {
                return L10n.ellipsized(size)
            }
            let hasUnknownFolder = selection.values.contains { $0.isDirectory && folderSizes[$0.id] == nil }
            return hasUnknownFolder ? L10n.Offline.selectionAtLeast(size) : size
        }

        var isOverFreeSpace: Bool {
            @Dependency(\.deviceStorage) var deviceStorage
            return !isEstimating && estimatedBytes > deviceStorage.freeBytes()
        }

        func isSelected(_ item: FileItem) -> Bool {
            selection[item.id] != nil
        }

        func isAlreadyOffline(_ item: FileItem) -> Bool {
            alreadyOfflineIDs.contains(item.id)
        }
    }

    /// A folder's listing and which of its items are already offline, checked on disk off the main
    /// thread before the listing reaches the reducer.
    public struct Listing: Equatable, Sendable {
        public let items: [FileItem]
        let alreadyOfflineIDs: Set<String>
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case itemsResponse(Result<Listing, FilesClientError>)
        case folderButtonTapped(FileItem)
        case backButtonTapped
        case locationButtonTapped(String)
        case breadcrumbButtonTapped(path: String)
        case searchQueryChanged(String)
        case selectionToggled(FileItem)
        case folderSizeResponse(path: String, Result<Int64, FilesClientError>)
        case listedFolderSizesResponse([FileItem.ID: FolderSize])
        case retryButtonTapped
        case confirmButtonTapped
        case cancelButtonTapped
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case confirmed([FileItem])
            case cancelled
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.offlineFileStore) var offlineFileStore
    private enum CancelID: Hashable { case load, listedFolderSizes, folderSize(String) }

    init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.items.isEmpty, state.phase.shouldLoadOnAppear else { return .none }
                return load(&state)

            case let .locationButtonTapped(path):
                guard path != state.directoryPath else { return .none }
                state.navigationHistory.append(state.directoryPath)
                state.directoryPath = path
                return load(&state)

            case .retryButtonTapped:
                return load(&state)

            case let .searchQueryChanged(query):
                state.searchQuery = query
                return .none

            case let .itemsResponse(.success(listing)):
                state.phase = .loaded
                state.items = IdentifiedArray(
                    uniqueElements: FileItem.sortedAlphabetically(listing.items)
                )
                state.alreadyOfflineIDs = listing.alreadyOfflineIDs
                if state.directoryPath.isEmpty {
                    state.locations = state.items.filter(\.isDirectory)
                }
                return loadListedFolderSizes(state)

            case let .listedFolderSizesResponse(sizes):
                for (id, entry) in sizes where state.folderSizes[id] == nil {
                    state.folderSizes[id] = entry.shownBytes
                }
                return .none

            case let .itemsResponse(.failure(error)):
                state.phase = .failed(error == .sessionExpired ? error.userMessage : L10n.Offline.selectionLoadFailed)
                return .none

            case let .folderButtonTapped(folder):
                guard folder.isDirectory else { return .none }
                state.navigationHistory.append(state.directoryPath)
                state.directoryPath = folder.id
                return load(&state)

            case .backButtonTapped:
                guard let previous = state.navigationHistory.popLast() else { return .none }
                state.directoryPath = previous
                return load(&state)

            case let .breadcrumbButtonTapped(path):
                guard path != state.directoryPath else { return .none }
                state.navigationHistory = state.navigationHistory.filter { entry in
                    entry.isEmpty ? !path.isEmpty : path.hasPrefix(entry + "/")
                }
                state.directoryPath = path
                return load(&state)

            case let .selectionToggled(item):
                // An already pinned file can't be toggled or re queued.
                guard !state.alreadyOfflineIDs.contains(item.id) else { return .none }
                if state.selection[item.id] != nil {
                    state.selection[item.id] = nil
                    state.estimatingPaths.remove(item.id)
                    return .cancel(id: CancelID.folderSize(item.id))
                }
                state.selection[item.id] = item
                guard item.isDirectory else { return .none }
                state.estimatingPaths.insert(item.id)
                let serverURL = state.serverURL
                let filesClient = filesClient
                let path = item.id
                return .run { send in
                    try await send(.folderSizeResponse(path: path, apiResult {
                        guard let size = try await filesClient.fetchMetadata(serverURL, path).directory?.totalSize
                        else {
                            throw FilesClientError.decoding("Folder metadata carried no size.")
                        }
                        return size
                    }))
                }
                .cancellable(id: CancelID.folderSize(path), cancelInFlight: true)

            case let .folderSizeResponse(path, .success(size)):
                state.estimatingPaths.remove(path)
                // Ignore a size for a folder the user has since deselected.
                guard state.selection[path] != nil else { return .none }
                state.folderSizes[path] = size
                return .none

            case let .folderSizeResponse(path, .failure):
                state.estimatingPaths.remove(path)
                return .none

            case .confirmButtonTapped:
                guard state.canConfirm else { return .none }
                return .send(.delegate(.confirmed(Array(state.selection.values))))

            case .cancelButtonTapped:
                return .send(.delegate(.cancelled))

            case .delegate:
                return .none
            }
        }
    }

    private func loadListedFolderSizes(_ state: State) -> Effect<Action> {
        let paths = state.items.filter(\.isDirectory).map(\.id)
        guard !paths.isEmpty else { return .none }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            guard let sizes = try? await filesClient.folderSizes(serverURL, paths), !sizes.isEmpty else { return }
            await send(.listedFolderSizesResponse(sizes))
        }
        .cancellable(id: CancelID.listedFolderSizes, cancelInFlight: true)
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.phase = .loading
        state.items = []
        state.searchQuery = ""
        let serverURL = state.serverURL
        let directoryPath = state.directoryPath
        let filesClient = filesClient
        let offlineFileStore = offlineFileStore
        return .run { send in
            let response = try await apiResult { try await filesClient.browse(serverURL, directoryPath) }
            await send(.itemsResponse(response.map { result in
                Listing(items: result.items, alreadyOfflineIDs: Self.alreadyOffline(result.items, in: offlineFileStore))
            }))
        }
        .cancellable(id: CancelID.load, cancelInFlight: true)
    }

    /// Items already available offline are shown pre checked and dimmed, and are never re downloaded:
    /// a file whose bytes are pinned, or a folder covered by a pinned root (the folder itself was
    /// pinned, or an ancestor of it was).
    private static func alreadyOffline(_ items: [FileItem], in offlineFileStore: OfflineFileStore) -> Set<String> {
        let pinnedRoots = offlineFileStore.pinnedRoots()
        return Set(items.compactMap { item in
            if item.isDirectory {
                return pinnedRoots.keeps(item.id) ? item.id : nil
            }
            return offlineFileStore.localURL(item) != nil ? item.id : nil
        })
    }
}
