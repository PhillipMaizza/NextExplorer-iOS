import CoreModels
import Foundation

struct SplitBreadcrumb: Equatable {
    enum Root: Equatable {
        case browse
        case favorite(title: String, path: String)
        case receivedShare(title: String, path: String)
    }

    let directoryPath: String
    let root: Root

    func openAction(path: String, title: String) -> MainTabFeature.Action {
        switch root {
        case .browse: .browse(.directoryOpenRequested(path: path, title: title))
        case .favorite: .favorites(.directoryOpenRequested(path: path, title: title))
        case .receivedShare: path.isEmpty
            ? .sharedWithMeRequested
            : .sharedBrowse(.directoryOpenRequested(path: path, title: title))
        }
    }
}

extension MainTabFeature.State {
    var splitBreadcrumb: SplitBreadcrumb? {
        let directoryPath: String
        let isSelecting: Bool
        switch selectedTab {
        case .browse:
            directoryPath = browse.currentDirectoryPath
            isSelecting = browse.path.last?.isSelecting ?? browse.root.isSelecting
        case .favorites:
            directoryPath = favorites.path.last?.directoryPath ?? ""
            isSelecting = favorites.path.last?.isSelecting ?? false
        case .shared:
            directoryPath = sharedBrowse.path.last?.directoryPath ?? ""
            isSelecting = sharedBrowse.path.last?.isSelecting ?? false
        case .downloads, .settings, .trash:
            return nil
        }
        guard !directoryPath.isEmpty, !isSelecting else { return nil }
        return SplitBreadcrumb(directoryPath: directoryPath, root: root(of: directoryPath))
    }

    private func root(of directoryPath: String) -> SplitBreadcrumb.Root {
        if selectedTab == .favorites {
            return .favorite(
                title: favorites.path.first?.title ?? "",
                path: favorites.path.first?.directoryPath ?? ""
            )
        }
        if let shareRoot = ReceivedShareSpace.shareRoot(of: directoryPath) {
            return .receivedShare(title: receivedShareTitle(root: shareRoot), path: shareRoot)
        }
        return .browse
    }

    func receivedShareTitle(root: String) -> String {
        sharedBrowse.path.last?.shareName
            ?? shared.withMe.first { $0.receivedPath == root }?.itemName
            ?? sharedBrowse.path.first { $0.directoryPath == root }?.title
            ?? (root as NSString).lastPathComponent
    }
}
