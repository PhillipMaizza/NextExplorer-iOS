import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization

extension FavoritesFeature {
    func reducePathDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .path(.element(id: id, action: .delegate(.openFolder(item)))):
            state.forwardStack = []
            state.path.append(BrowseNavigation.screen(
                for: item,
                serverURL: state.serverURL,
                openedFrom: state.path[id: id]
            ))
            return .none

        case let .path(.element(id: _, action: .delegate(.openPath(path, title)))):
            return .send(.directoryOpenRequested(path: path, title: title))

        case let .path(.element(id: _, action: .delegate(.revealInFolder(path, title, itemID)))):
            state.forwardStack = []
            BrowseNavigation.push(to: path, title: title, serverURL: state.serverURL, stack: &state.path)
            BrowseNavigation.reveal(.select(itemID), on: &state.path)
            return .none

        case .path(.element(id: _, action: .delegate(.favoritesChanged))):
            return .send(.delegate(.favoritesChanged))

        case .path(.element(id: _, action: .delegate(.directoryContentsChanged))):
            return .send(.pathStackRefreshRequested)

        case .path(.element(id: _, action: .delegate(.openDownloadsTapped))):
            return .send(.delegate(.openDownloadsTapped))

        case .path(.element(id: _, action: .delegate(.goToSharedTab))):
            return .send(.delegate(.goToSharedTab))

        case .path(.element(id: _, action: .delegate(.openTrashTapped))):
            return .send(.delegate(.openTrashTapped))

        case let .path(.element(id: _, action: .delegate(.uploadRequested(files)))):
            return .send(.delegate(.uploadRequested(files)))

        case .offlineAvailabilityChanged:
            var effects: [Effect<Action>] = state.path.ids
                .map { .send(.path(.element(id: $0, action: .offlineAvailabilityRequested))) }
            if state.fileSearchResults != nil {
                effects.append(.send(.computeSearchOnDevice))
            }
            return .merge(effects)

        default:
            return reduceNavigateToDirectoryAndSyncPathStack(&state, action)
        }
    }

    func reduceNavigateToDirectoryAndSyncPathStack(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .directoryOpenRequested(path, title):
            state.jump(to: path, title: title, serverURL: state.serverURL)
            return .none

        case .pathStackRefreshRequested:
            return .merge(state.path.ids.map { .send(.path(.element(id: $0, action: .refreshButtonTapped))) })

        case let .refreshDirectory(path):
            let effects = state.path.ids
                .filter { state.path[id: $0]?.directoryPath == path }
                .map { Effect<Action>.send(.path(.element(id: $0, action: .refreshButtonTapped))) }
            return .merge(effects)

        case .path, .delegate:
            return .none

        default:
            return .none
        }
    }
}
