import ComposableArchitecture
import Foundation
import Localization

public enum FolderContentsChange: Equatable, Sendable {
    case folders([String])
    case everything
}

extension BrowseFeature {
    static func folderContentsChange(after action: Action, directoryPath: String) -> FolderContentsChange? {
        switch action {
        case .renameResponse(.success), .newItem(.delegate(.created)),
             .delete(.delegate(.deleted)),
             .delete(.delegate(.bulkDeleted)), .archive(.delegate(.extracted)), .archive(.delegate(.compressed)),
             .preview(.textSaveResponse(_, .success)):
            .folders([directoryPath])
        case .transfer(.delegate(.transferred)), .undoResponse(.success), .redoResponse(.success):
            .everything
        default:
            nil
        }
    }
}

#if os(macOS)
    extension FolderContentsChange {
        func refresh<Action>(directory: (String) -> Action, everything: Action) -> Effect<Action> {
            switch self {
            case let .folders(paths):
                .merge(paths.map { .send(directory($0)) })
            case .everything:
                .send(everything)
            }
        }
    }

    extension BrowseTabFeature {
        static func folderContentsChange(after action: Action) -> FolderContentsChange? {
            switch action {
            case let .root(.delegate(.contentsChanged(change))),
                 let .path(.element(_, .delegate(.contentsChanged(change)))):
                change
            default:
                nil
            }
        }
    }

    extension MainTabFeature {
        static func macSavedMessage(count: Int, lastSavedURL: URL) -> String {
            let folderName = lastSavedURL.deletingLastPathComponent().lastPathComponent
            return count == 1
                ? L10n.Browse.downloadSavedTo(folderName)
                : L10n.Browse.downloadSavedAllTo(count, folderName)
        }

        static func syncSections(after action: Action) -> Effect<Action> {
            if case let .browse(browseAction) = action,
               let change = BrowseTabFeature.folderContentsChange(after: browseAction)
            {
                return change.refresh(
                    directory: { FavoritesFeature.Action.stack(.refreshRequested(path: $0)) },
                    everything: .stack(.refreshAllRequested)
                )
                .map(Action.favorites)
            }
            if case let .favorites(favoritesAction) = action,
               let change = FavoritesFeature.folderContentsChange(after: favoritesAction)
            {
                return change.refresh(
                    directory: BrowseTabFeature.Action.refreshDirectory,
                    everything: .pathStackRefreshRequested
                )
                .map(Action.browse)
            }
            return .none
        }
    }

    extension FavoritesFeature {
        static func folderContentsChange(after action: Action) -> FolderContentsChange? {
            guard case let .stack(.path(.element(_, .delegate(.contentsChanged(change))))) = action else { return nil }
            return change
        }
    }
#endif
