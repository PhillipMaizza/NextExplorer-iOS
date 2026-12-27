import ComposableArchitecture
import CoreModels
import FilesClient
import FilesSupport
import Foundation

@Reducer
public struct ItemInspectorFeature {
    enum Screen: Hashable, Sendable {
        case folder(String)
        case favorites
    }

    fileprivate enum Request: Hashable {
        case info, permissions, sharedLinks
    }

    fileprivate struct CancelID: Hashable {
        let screen: Screen
        let request: Request
    }

    @ObservableState
    public struct State: Equatable, Sendable {
        var infoItem: FileItem?
        var infoMetadata: FileMetadata?
        var infoUsage: StorageUsage?
        var infoPhase: DataPhase = .idle
        var infoPermissions: FilePermissions?
        var sharedLinks: [Share]?
        var infoSource = BrowseFeature.InfoSource.browse
        let serverURL: URL
        let screen: Screen

        init(serverURL: URL, screen: Screen) {
            self.serverURL = serverURL
            self.screen = screen
        }

        fileprivate func cancelID(_ request: Request) -> CancelID {
            CancelID(screen: screen, request: request)
        }
    }

    public enum Action: Equatable, Sendable {
        case infoButtonTapped(FileItem)
        case infoLoadRequested(FileItem, settle: Duration?)
        case infoRetryButtonTapped
        case selectionInfoShown
        case searchPanelOpened
        case searchResultInspected(SearchResultItem)
        case sourceSet(BrowseFeature.InfoSource)
        case infoDismissed
        case infoItemRemoved(FileItem.ID)
        case infoPermissionsRequested
        case infoPermissionsLoaded(FilePermissions?)
        case sharedLinksRequested
        case sharedLinksLoaded([Share]?)
        case infoMetadataResponse(Result<FileMetadata, FilesClientError>)
        case infoUsageResponse(Result<StorageUsage, FilesClientError>)
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            case tapped(FileItem)
            case loadStarted
        }
    }

    init() {}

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
        return .merge(.cancel(id: state.cancelID(.info)), .cancel(id: state.cancelID(.permissions)))
    }

    /// `settle` holds the requests back a moment, for an inspector following the selection: arrow
    /// keys skipping past rows then never ask the server for each one (a folder's size is a scan).
    func loadInfo(_ state: inout State, item: FileItem, settle: Duration? = nil) -> Effect<Action> {
        state.infoSource = .browse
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
        guard let item = state.infoItem else { return .cancel(id: state.cancelID(.permissions)) }
        return FileInfoLoad.permissionsEffect(
            path: item.id,
            serverURL: state.serverURL,
            response: Action.infoPermissionsLoaded
        )
        .cancellable(id: state.cancelID(.permissions), cancelInFlight: true)
    }

    func reduceInfoSource(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .selectionInfoShown:
            let close = closeInfo(&state)
            state.infoSource = .selection
            return close

        case .searchPanelOpened:
            let close = closeInfo(&state)
            state.infoSource = .search(nil)
            return close

        case let .searchResultInspected(result):
            let load = loadInfo(&state, item: result.actionItem)
            state.infoSource = .search(result)
            return load

        case let .sourceSet(source):
            state.infoSource = source
            return .none

        default:
            return .none
        }
    }

    func reduceInfoDetails(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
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

        default:
            return .none
        }
    }

    func reduceInspector(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .infoButtonTapped(item):
            return .merge(loadInfo(&state, item: item), .send(.delegate(.tapped(item))))

        case let .infoLoadRequested(item, settle):
            return .merge(loadInfo(&state, item: item, settle: settle), .send(.delegate(.loadStarted)))

        case .infoRetryButtonTapped:
            guard let item = state.infoItem else { return .none }
            return loadInfo(&state, item: item)

        case .selectionInfoShown, .searchPanelOpened, .searchResultInspected, .sourceSet, .delegate:
            return reduceInfoSource(&state, action)

        case .infoDismissed:
            return closeInfo(&state)

        case let .infoItemRemoved(id):
            guard state.infoItem?.id == id else { return .none }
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

        case .infoPermissionsRequested, .infoPermissionsLoaded, .sharedLinksRequested, .sharedLinksLoaded:
            return reduceInfoDetails(&state, action)
        }
    }
}
