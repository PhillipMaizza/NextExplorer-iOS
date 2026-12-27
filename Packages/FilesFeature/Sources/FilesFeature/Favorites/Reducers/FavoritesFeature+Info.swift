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
            guard state.inspector.infoItem != nil, ids.count == 1, let favorite = state.favorite(id: ids.first),
                  favorite.path != state.inspector.infoItem?.id
            else { return .none }
            return showInfo(favorite)

        case .infoSelectionButtonTapped:
            guard state.tableSelection.count == 1, let favorite = state.favorite(id: state.tableSelection.first)
            else { return .none }
            guard favorite.path != state.inspector.infoItem?.id else { return .send(.inspector(.infoDismissed)) }
            return showInfo(favorite)

        case let .infoButtonTapped(favorite):
            return showInfo(favorite)

        case .closeInspectorRequested:
            guard let id = state.stack.path.ids.last else { return .send(.inspector(.infoDismissed)) }
            return .send(.stack(.path(.element(id: id, action: .inspector(.infoDismissed)))))

        case .sharedLinksRequested:
            guard state.isInspectorShown else { return .none }
            return .send(.inspector(.sharedLinksRequested))

        case .infoShareButtonTapped:
            guard let item = state.inspector.infoItem else { return .none }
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

    private func showInfo(_ favorite: Favorite) -> Effect<Action> {
        .send(.inspector(.infoLoadRequested(favorite.fileItem(modified: date.now), settle: nil)))
    }
}

extension FavoritesFeature.State {
    fileprivate func favorite(id: Favorite.ID?) -> Favorite? {
        id.flatMap { favorites[id: $0] }
    }

    var isInspectorShown: Bool {
        inspector.infoItem != nil && stack.path.isEmpty
    }

    var infoSharedLinks: [Share]? {
        guard let infoItem = inspector.infoItem else { return nil }
        return FileInfoLoad.links(inspector.sharedLinks, at: infoItem.id)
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
