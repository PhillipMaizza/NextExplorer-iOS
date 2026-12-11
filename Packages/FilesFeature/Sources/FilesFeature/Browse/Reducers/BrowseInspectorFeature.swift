import ComposableArchitecture
import CoreModels
import FilesClient
import Foundation

@Reducer
public struct BrowseInspectorFeature {
    public struct State: Equatable {
        var infoItem: FileItem?
        var infoMetadata: FileMetadata?
        var infoUsage: StorageUsage?
        var infoPhase: DataPhase = .idle
        var infoPermissions: FilePermissions?
        var sharedLinks: [Share]?
        var infoSource = BrowseFeature.InfoSource.browse
        var serverURL: URL
        var directoryPath: String
        var hasPreview = false
        var searchHits: IdentifiedArrayOf<SearchResultItem>?
    }

    public enum Action: Equatable, Sendable {
        case infoTapped(FileItem)
        case infoDismissed
        case infoPermissionsRequested
        case infoPermissionsLoaded(FilePermissions?)
        case sharedLinksRequested
        case sharedLinksLoaded([Share]?)
        case infoMetadataResponse(Result<FileMetadata, FilesClientError>)
        case infoUsageResponse(Result<StorageUsage, FilesClientError>)
    }

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce(reduceInspector)
    }

    func closeInfo(_ state: inout State) -> Effect<Action> {
        state.infoItem = nil
        state.infoMetadata = nil
        state.infoUsage = nil
        state.infoPhase = .idle
        state.infoPermissions = nil
        state.infoSource = .browse
        return .merge(.cancel(id: state.cancelID(.info)), .cancel(id: state.cancelID(.infoPermissions)))
    }

    /// `settle` holds the requests back a moment, for an inspector following the selection: arrow
    /// keys skipping past rows then never ask the server for each one (a folder's size is a scan).
    func loadInfo(_ state: inout State, item: FileItem, settle: Duration? = nil) -> Effect<Action> {
        state.infoSource = state.hasPreview ? .preview : .browse
        state.infoItem = item
        state.infoMetadata = nil
        state.infoUsage = nil
        state.infoPhase = .loading
        return FileInfoLoad.effect(
            for: item,
            serverURL: state.serverURL,
            settle: settle,
            metadata: Action.infoMetadataResponse,
            usage: Action.infoUsageResponse
        )
        .cancellable(id: state.cancelID(.info), cancelInFlight: true)
    }

    func loadPermissions(_ state: inout State) -> Effect<Action> {
        state.infoPermissions = nil
        guard let item = state.infoItem else { return .cancel(id: state.cancelID(.infoPermissions)) }
        return FileInfoLoad.permissionsEffect(
            path: item.id,
            serverURL: state.serverURL,
            response: Action.infoPermissionsLoaded
        )
        .cancellable(id: state.cancelID(.infoPermissions), cancelInFlight: true)
    }

    func reduceInspector(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .infoTapped(item):
            let load = loadInfo(&state, item: item)
            if let hit = state.searchHits?[id: item.id] {
                state.infoSource = .search(hit)
            }
            return load

        case .infoDismissed:
            return closeInfo(&state)

        case let .infoMetadataResponse(.success(metadata)):
            state.infoPhase = .loaded
            state.infoMetadata = metadata
            if case .search = state.infoSource, let item = state.infoItem, item.size != metadata.size {
                state.infoItem = item.changing(dateModified: metadata.dateModified, size: metadata.size)
            }
            return .none

        case let .infoMetadataResponse(.failure(error)):
            state.infoPhase = .failed(error.userMessage)
            return .none

        case let .infoUsageResponse(.success(usage)):
            // Kept only when the server actually reported disk figures: a denied path
            // answers all zeros, which the "Server disk" section shouldn't show.
            state.infoUsage = usage.isMeaningful ? usage : nil
            return .none

        case .infoUsageResponse(.failure):
            return .none

        case .infoPermissionsRequested:
            return loadPermissions(&state)

        case let .infoPermissionsLoaded(permissions):
            state.infoPermissions = permissions
            return .none

        case .sharedLinksRequested:
            guard state.infoItem != nil else { return .none }
            return FileInfoLoad.sharedLinksEffect(serverURL: state.serverURL, response: Action.sharedLinksLoaded)
                .cancellable(id: state.cancelID(.sharedLinks), cancelInFlight: true)

        case let .sharedLinksLoaded(links):
            state.sharedLinks = links
            return .none
        }
    }
}

extension BrowseInspectorFeature.State {
    func cancelID(_ id: BrowseFeature.CancelID) -> BrowseFeature.ScreenCancelID {
        BrowseFeature.ScreenCancelID(directoryPath: directoryPath, id: id)
    }
}

extension BrowseFeature.State {
    var inspectorContext: BrowseInspectorFeature.State {
        get {
            BrowseInspectorFeature.State(
                infoItem: infoItem,
                infoMetadata: infoMetadata,
                infoUsage: infoUsage,
                infoPhase: infoPhase,
                infoPermissions: infoPermissions,
                sharedLinks: sharedLinks,
                infoSource: infoSource,
                serverURL: serverURL,
                directoryPath: directoryPath,
                hasPreview: previewItem != nil,
                searchHits: isSearching ? searchResults : nil
            )
        }
        set {
            infoItem = newValue.infoItem
            infoMetadata = newValue.infoMetadata
            infoUsage = newValue.infoUsage
            infoPhase = newValue.infoPhase
            infoPermissions = newValue.infoPermissions
            sharedLinks = newValue.sharedLinks
            infoSource = newValue.infoSource
        }
    }
}
