import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension DestinationPickerFeature {
    func drill(_ state: inout State, into path: String) -> Effect<Action> {
        state.pendingFileSelection = nil
        state.navigationHistory.append(state.directoryPath)
        return go(&state, to: path)
    }

    func go(_ state: inout State, to path: String) -> Effect<Action> {
        if state.directoryPath != path || !state.searchQuery.isEmpty {
            clearHighlight(&state)
        }
        state.directoryPath = path
        state.folders = []
        state.searchQuery = ""
        state.searchResults = []
        return load(&state)
    }

    func loadRecents(_ state: State) -> Effect<Action> {
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            await send(.recentsResponse((try? filesClient.recentDestinations(serverURL)) ?? []))
        }
        .cancellable(id: CancelID.recents, cancelInFlight: true)
    }

    func loadLocations(_ state: State) -> Effect<Action> {
        guard !state.purpose.isPickingFile else { return .none }
        let serverURL = state.serverURL
        let filesClient = filesClient
        return .run { send in
            let volumes = await (try? filesClient.browse(serverURL, ""))?.items.filter(\.isDirectory) ?? []
            let hasPersonal = await filesClient.isPersonalSpaceOffered(serverURL)
            let personal = hasPersonal ? [Self.personalSpaceFolder] : []
            await send(.locationsResponse(personal + volumes.sorted(by: Self.byName)))
        }
        .cancellable(id: CancelID.locations, cancelInFlight: true)
    }

    func truncateHistory(_ state: inout State, to path: String) {
        state.navigationHistory = state.navigationHistory.filter { entry in
            entry.isEmpty ? !path.isEmpty : path.hasPrefix(entry + "/")
        }
    }

    static func choices(from items: [FileItem], for state: State) -> [FileItem] {
        guard state.purpose.isPickingFile else {
            return items.filter(\.isDirectory).sorted(by: byName)
        }
        let source = state.items.first?.id
        return items
            .filter { $0.id != source }
            .sorted { $0.isDirectory == $1.isDirectory ? byName($0, $1) : $0.isDirectory }
    }

    static func byName(_ lhs: some FolderNamed, _ rhs: some FolderNamed) -> Bool {
        lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
    }

    static let personalSpaceFolder = FileItem(
        name: PersonalSpace.rootPath,
        path: "",
        dateModified: .distantPast,
        size: 0,
        kind: FileItem.directoryKind
    )

    func load(_ state: inout State) -> Effect<Action> {
        state.phase = .loading
        state.searchPhase = .idle
        state.currentAccess = nil
        state.selectedFilePath = nil
        state.selectedFolderPath = nil
        state.files = []
        state.newFolder = nil
        let serverURL = state.serverURL
        let directoryPath = state.directoryPath
        let filesClient = filesClient
        guard state.purpose != .serverFolder else {
            return .run { send in
                try await send(.serverFoldersResponse(apiResult {
                    try await filesClient.browseAdminDirectories(serverURL, directoryPath.isEmpty ? nil : directoryPath)
                }))
            }
            .cancellable(id: CancelID.load, cancelInFlight: true)
        }
        return .merge(
            .cancel(id: CancelID.search),
            .run { send in
                try await send(.foldersResponse(apiResult { try await filesClient.browse(serverURL, directoryPath) }))
                guard directoryPath.isEmpty, await filesClient.isPersonalSpaceOffered(serverURL) else { return }
                await send(.personalSpaceAvailable)
            }
            .cancellable(id: CancelID.load, cancelInFlight: true)
        )
    }

    func search(_ state: inout State, isDebounced: Bool = true) -> Effect<Action> {
        let term = SearchTerm(state.searchQuery)
        guard state.showsSearchResults else {
            state.searchResults = []
            state.searchPhase = .idle
            return .cancel(id: CancelID.search)
        }
        state.searchPhase = .loading
        let serverURL = state.serverURL
        let scope = state.directoryPath
        let query = term.text
        let limit = state.purpose.isPickingFile ? Constants.fileSearchLimit : Constants.folderSearchLimit
        let filesClient = filesClient
        let clock = clock
        return .run { send in
            if isDebounced {
                try await clock.sleep(for: FilesClient.searchDebounce)
            }
            try await send(.searchResultsResponse(
                apiResult { try await filesClient.search(serverURL, scope, query, limit).items },
                term: query
            ))
        }
        .cancellable(id: CancelID.search, cancelInFlight: true)
    }
}
