import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

/// The modal folder chooser presented for "Move" and "Upload". Navigates the same
/// `GET /api/browse` tree `BrowseFeature` uses, folders only, in place. It never performs the
/// action itself: confirming hands the chosen path back to `BrowseFeature` via
/// `delegate(.confirmed(destination:))`, which owns the transfer / upload effect.
@Reducer
public struct DestinationPickerFeature {
    enum Constants {
        static let fileSearchLimit = 50
        static let folderSearchLimit = 500
    }

    public enum Purpose: Equatable, Sendable {
        case move, copy, upload, restore, replaceFile, launchFolder, accessRule, serverFolder

        var isForFoldersOnly: Bool {
            switch self {
            case .launchFolder, .accessRule, .serverFolder: true
            case .move, .copy, .upload, .restore, .replaceFile: false
            }
        }

        public var transferOperation: TransferOperation {
            switch self {
            case .copy: .copy
            case .move, .upload, .restore, .replaceFile, .launchFolder, .accessRule, .serverFolder: .move
            }
        }

        var isPickingFile: Bool {
            self == .replaceFile
        }
    }

    public enum Action: Equatable, Sendable {
        case onAppear
        case foldersResponse(Result<BrowseResult, FilesClientError>)
        case serverFoldersResponse(Result<AdminDirectoryListing, FilesClientError>)
        case locationsResponse([FileItem])
        case locationButtonTapped(String)
        case newFolderButtonTapped
        case newFolderConfirmed
        case newFolder(PresentationAction<NewFolderFeature.Action>)
        case newFolderResponse(Result<FileItem, FilesClientError>)
        case personalSpaceAvailable
        case searchQueryChanged(String)
        case searchResultsResponse(Result<[SearchResultItem], FilesClientError>, term: String)
        case searchResultButtonTapped(SearchResultItem)
        case recentsResponse([String])
        case recentButtonTapped(String)
        case folderButtonTapped(FileItem)
        /// `.replaceFile`: the row now highlighted, a file to pick or a folder to ignore.
        case rowSelected(String?)
        case rowOpened(String)
        case rowDoubleClicked(String)
        /// A breadcrumb segment tap: jump straight to `path` (same behavior as the bottom
        /// `BrowseBreadcrumbBar`).
        case breadcrumbButtonTapped(path: String)
        case backButtonTapped
        case retryButtonTapped
        case confirmButtonTapped
        case cancelButtonTapped
        case delegate(Delegate)

        public enum Delegate: Equatable, Sendable {
            case confirmed(destination: String)
            case cancelled
        }
    }

    @Dependency(\.filesClient) var filesClient
    @Dependency(\.continuousClock) var clock
    enum CancelID { case load, search, recents, locations, newFolder }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                guard state.folders.isEmpty, state.phase.errorMessage == nil,
                      state.phase != .loading else { return .none }
                // One after the other: the folders are what the user is waiting for, and a fixed order
                // keeps the two answers from racing each other.
                guard state.purpose != .serverFolder else { return load(&state) }
                return .concatenate(load(&state), loadRecents(state), loadLocations(state))

            case .retryButtonTapped where state.showsSearchResults && state.searchPhase.errorMessage != nil:
                return search(&state, isDebounced: false)

            case .retryButtonTapped:
                guard state.purpose != .serverFolder, state.recents.isEmpty, state.locations.isEmpty else {
                    return load(&state)
                }
                return .concatenate(load(&state), loadRecents(state), loadLocations(state))

            case let .foldersResponse(.success(result)):
                state.phase = .loaded
                state.currentAccess = result.access
                state.shareName = result.shareInfo?.name
                state.folders = IdentifiedArray(
                    Self.choices(from: result.items, for: state), uniquingIDsWith: { first, _ in first }
                )
                state.files = state.purpose.isPickingFile || state.purpose.isForFoldersOnly || state.directoryPath
                    .isEmpty
                    ? []
                    : result.items.filter { !$0.isDirectory }.sorted(by: Self.byName)
                state.selectedFilePath = state.pendingFileSelection.flatMap { state.folders[id: $0] }
                    .flatMap { $0.isDirectory ? nil : $0.id }
                state.pendingFileSelection = nil
                if let path = state.selectedFilePath {
                    state.highlightedRow = path
                }
                return .none

            case .personalSpaceAvailable:
                guard state.phase == .loaded, state.directoryPath.isEmpty, !state.purpose.isPickingFile,
                      state.folders[id: PersonalSpace.rootPath] == nil else { return .none }
                state.folders.insert(Self.personalSpaceFolder, at: 0)
                return .none

            case let .serverFoldersResponse(.success(listing)):
                state.phase = .loaded
                state.directoryPath = listing.current
                if listing.parent == nil {
                    state.serverRoot = listing.current
                }
                state.folders = IdentifiedArray(
                    listing.directories.map(FileItem.init(serverDirectory:)).sorted(by: Self.byName),
                    uniquingIDsWith: { first, _ in first }
                )
                return .none

            case let .foldersResponse(.failure(error)), let .serverFoldersResponse(.failure(error)):
                state
                    .phase = .failed(
                        error == .sessionExpired
                            ? L10n.Error.sessionExpired
                            : L10n.Browse.destinationPickerLoadFailed
                    )
                return .none

            case let .searchQueryChanged(query):
                // A typed space or a resent binding leaves the term unchanged: the pending
                // search keeps its debounce instead of starting over.
                let isNewTerm = SearchTerm(query) != SearchTerm(state.searchQuery)
                let queryChanged = query != state.searchQuery
                state.searchQuery = query
                if queryChanged {
                    clearHighlight(&state)
                }
                guard isNewTerm else { return .none }
                state.selectedFolderPath = nil
                return search(&state)

            case let .searchResultsResponse(_, term) where term != SearchTerm(state.searchQuery).text:
                return state.searchPhase == .loading ? search(&state, isDebounced: false) : .none

            case let .searchResultsResponse(.success(results), _):
                state.searchPhase = .loaded
                let source = state.purpose.isPickingFile ? state.items.first?.id : nil
                state.searchResults = IdentifiedArray(
                    results
                        .filter { ($0.isDirectory || state.purpose.isPickingFile) && $0.id != source }
                        .sorted(by: Self.byName),
                    uniquingIDsWith: { first, _ in first }
                )
                return .none

            case let .searchResultsResponse(.failure(error), _):
                state.searchResults = []
                state.searchPhase = .failed(
                    error == .sessionExpired
                        ? L10n.Error.sessionExpired
                        : L10n.Browse.searchFailed
                )
                return .none

            case let .searchResultButtonTapped(result):
                return open(result, in: &state)

            case let .folderButtonTapped(folder):
                guard folder.isDirectory else { return .none }
                return drill(&state, into: folder.id)

            case let .recentsResponse(paths):
                // Paths come from the server; a blank or repeated one would only break the list.
                state.recents = paths.reduce(into: []) { result, path in
                    if !path.isEmpty, !result.contains(path) {
                        result.append(path)
                    }
                }
                return .none

            case let .locationsResponse(locations):
                state.locations = locations
                return .none

            case let .locationButtonTapped(path), let .recentButtonTapped(path):
                guard path != state.directoryPath else { return .none }
                return drill(&state, into: path)

            case .newFolderButtonTapped:
                guard state.canCreateFolder else { return .none }
                state.newFolder = NewFolderFeature.State()
                return .none

            case .newFolder(.dismiss):
                return .cancel(id: CancelID.newFolder)

            case .newFolder:
                return .none

            case .newFolderConfirmed:
                guard let draft = state.newFolder, draft.canCreate else { return .none }
                state.newFolder?.phase = .loading
                let serverURL = state.serverURL
                let path = state.directoryPath
                let name = draft.trimmedName
                let filesClient = filesClient
                return .run { send in
                    try await send(.newFolderResponse(apiResult { try await filesClient.createFolder(
                        serverURL,
                        path,
                        name
                    ) }))
                }
                .cancellable(id: CancelID.newFolder, cancelInFlight: true)

            case let .newFolderResponse(.success(folder)):
                state.newFolder = nil
                guard folder.path == state.directoryPath else { return .none }
                #if os(iOS)
                    return drill(&state, into: folder.id)
                #else
                    state.folders[id: folder.id] = folder
                    state.folders.sort(by: Self.byName)
                    state.searchQuery = ""
                    state.selectedFolderPath = folder.id
                    state.highlightedRow = folder.id
                    return .none
                #endif

            case let .newFolderResponse(.failure(error)):
                state.newFolder?.phase = .failed(error.userMessage)
                return .none

            case let .breadcrumbButtonTapped(path):
                guard path != state.directoryPath else { return .none }
                truncateHistory(&state, to: path)
                return go(&state, to: path)

            case .backButtonTapped:
                guard let previous = state.navigationHistory.popLast() else { return .none }
                return go(&state, to: previous)

            case let .rowSelected(id):
                state.highlightedRow = id
                selectRow(id, in: &state)
                return .none

            case let .rowOpened(id):
                return openRow(id, in: &state)

            case let .rowDoubleClicked(id):
                guard !state.showsSearchResults, let folder = state.folders[id: id], !folder.isDirectory else {
                    return openRow(id, in: &state)
                }
                selectRow(folder.id, in: &state)
                if let path = state.selectedFilePath {
                    state.highlightedRow = path
                }
                return confirmation(for: state)

            case .confirmButtonTapped:
                return confirmation(for: state)

            case .cancelButtonTapped:
                return .send(.delegate(.cancelled))

            case .delegate:
                return .none
            }
        }
        .ifLet(\.$newFolder, action: \.newFolder) { NewFolderFeature() }
    }

    private func open(_ result: SearchResultItem, in state: inout State) -> Effect<Action> {
        guard result.isDirectory else {
            // A file found while replacing one: open its folder and pick it once listed.
            let effect = drill(&state, into: result.path)
            state.pendingFileSelection = result.id
            return effect
        }
        return drill(&state, into: result.id)
    }

    private func openRow(_ id: String, in state: inout State) -> Effect<Action> {
        if state.showsSearchResults {
            guard let result = state.searchResults[id: id] else { return .none }
            return open(result, in: &state)
        }
        guard let folder = state.folders[id: id], folder.isDirectory else { return .none }
        return drill(&state, into: folder.id)
    }

    func clearHighlight(_ state: inout State) {
        guard state.highlightedRow != nil else { return }
        state.highlightedRow = nil
        selectRow(nil, in: &state)
    }

    private func selectRow(_ id: String?, in state: inout State) {
        switch state.purpose {
        case .replaceFile:
            state.selectedFilePath = id.flatMap { state.folders[id: $0] }
                .flatMap { $0.isDirectory ? nil : $0.id }
        case .move, .copy, .launchFolder, .accessRule, .serverFolder:
            state.selectedFolderPath = id.flatMap { path in
                let isFolder = state.folders[id: path]?.isDirectory ?? state.searchResults[id: path]?
                    .isDirectory
                return isFolder == true ? path : nil
            }
        case .upload, .restore:
            break
        }
    }

    private func confirmation(for state: State) -> Effect<Action> {
        guard state.canConfirm else { return .none }
        switch state.purpose {
        case .replaceFile:
            return state.selectedFilePath.map { .send(.delegate(.confirmed(destination: $0))) } ?? .none
        case .move, .copy, .launchFolder, .accessRule, .serverFolder:
            return .send(.delegate(.confirmed(destination: state.transferDestination)))
        case .upload, .restore:
            return .send(.delegate(.confirmed(destination: state.directoryPath)))
        }
    }
}

/// Folder listings and folder search results, both sorted by name in the picker.
protocol FolderNamed {
    var name: String { get }
}

extension FileItem: FolderNamed {}
extension SearchResultItem: FolderNamed {}
