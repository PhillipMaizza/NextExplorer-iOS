import ComposableArchitecture
import CoreModels
import FilesClient
import FilesShareLinks
import FilesSupport
import Foundation

extension FavoritesFeature {
    func reduceInfo(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .tableSelectionChanged(ids):
            state.tableSelection = ids
            guard state.infoItem != nil, ids.count == 1, let favorite = state.favorite(id: ids.first),
                  favorite.path != state.infoItem?.id
            else { return .none }
            return loadInfo(&state, favorite: favorite)

        case .infoSelectionButtonTapped:
            guard state.tableSelection.count == 1, let favorite = state.favorite(id: state.tableSelection.first)
            else { return .none }
            guard favorite.path != state.infoItem?.id else { return closeInfo(&state) }
            return loadInfo(&state, favorite: favorite)

        case let .infoButtonTapped(favorite):
            return loadInfo(&state, favorite: favorite)

        case .infoDismissed:
            return closeInfo(&state)

        case .closeInspectorRequested:
            guard let id = state.stack.path.ids.last else { return closeInfo(&state) }
            return .send(.stack(.path(.element(id: id, action: .inspector(.infoDismissed)))))

        case .infoPermissionsRequested:
            state.infoPermissions = nil
            guard let item = state.infoItem else { return .cancel(id: CancelID.infoPermissions) }
            return FileInfoLoad.permissionsEffect(
                path: item.id,
                serverURL: state.serverURL,
                response: Action.infoPermissionsLoaded
            )
            .cancellable(id: CancelID.infoPermissions, cancelInFlight: true)

        case let .infoPermissionsLoaded(permissions):
            state.infoPermissions = permissions
            return .none

        default:
            return reduceInfoResponses(&state, action)
        }
    }

    func reduceInfoResponses(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .infoMetadataResponse(.success(metadata)):
            state.infoPhase = .loaded
            state.infoMetadata = metadata
            return .none

        case let .infoMetadataResponse(.failure(error)):
            state.infoPhase = .failed(error.userMessage)
            return .none

        case let .infoUsageResponse(.success(usage)):
            state.infoUsage = usage.isMeaningful ? usage : nil
            return .none

        case .infoUsageResponse(.failure):
            return .none

        default:
            return .none
        }
    }

    func reduceSharing(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .sharedLinksRequested:
            guard state.isInspectorShown else { return .none }
            return FileInfoLoad.sharedLinksEffect(serverURL: state.serverURL, response: Action.sharedLinksLoaded)
                .cancellable(id: CancelID.sharedLinks, cancelInFlight: true)

        case let .sharedLinksLoaded(links):
            state.sharedLinks = links
            return .none

        case .infoShareButtonTapped:
            guard let item = state.infoItem else { return .none }
            state.shareLink = CreateShareLinkFeature.State(
                serverURL: state.serverURL,
                itemName: item.name,
                itemPath: item.path,
                isDirectory: item.isDirectory,
                isWritable: false,
                shouldCheckWritability: true,
                now: date.now
            )
            return .none

        default:
            return .none
        }
    }

    private func loadInfo(_ state: inout State, favorite: Favorite) -> Effect<Action> {
        let item = favorite.fileItem(modified: date.now)
        state.infoItem = item
        state.infoMetadata = nil
        state.infoUsage = nil
        state.infoPhase = .loading
        return FileInfoLoad.effect(
            for: item,
            serverURL: state.serverURL,
            metadata: Action.infoMetadataResponse,
            usage: Action.infoUsageResponse
        )
        .cancellable(id: CancelID.info, cancelInFlight: true)
    }

    func closeInfo(_ state: inout State) -> Effect<Action> {
        state.infoItem = nil
        state.infoMetadata = nil
        state.infoUsage = nil
        state.infoPhase = .idle
        state.infoPermissions = nil
        return .merge(.cancel(id: CancelID.info), .cancel(id: CancelID.infoPermissions))
    }
}

extension FavoritesFeature.State {
    fileprivate func favorite(id: Favorite.ID?) -> Favorite? {
        id.flatMap { favorites[id: $0] }
    }

    var isInspectorShown: Bool {
        infoItem != nil && stack.path.isEmpty
    }

    var infoSharedLinks: [Share]? {
        guard let infoItem else { return nil }
        return FileInfoLoad.links(sharedLinks, at: infoItem.id)
    }
}

extension CreateShareLinkFeature.State: Identifiable {
    public var id: String {
        "\(itemPath)/\(itemName)"
    }
}

extension Favorite {
    func fileItem(modified: Date) -> FileItem {
        let parts = path.split(separator: "/").map(String.init)
        return FileItem(
            name: folderName,
            path: parts.dropLast().joined(separator: "/"),
            dateModified: modified,
            size: 0,
            kind: FileItem.directoryKind
        )
    }
}
