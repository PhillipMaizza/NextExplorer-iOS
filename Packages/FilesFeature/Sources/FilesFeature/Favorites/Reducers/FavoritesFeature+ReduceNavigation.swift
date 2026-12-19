import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension FavoritesFeature {
    func reduceStackDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .stack(.delegate(.browse(.favoritesChanged))):
            return .send(.delegate(.favoritesChanged))

        case let .stack(.delegate(.browse(.launchFolderToggleRequested(path)))):
            return .send(.delegate(.launchFolderToggleRequested(path: path)))

        case .stack(.delegate(.browse(.launchFolderInfoRequested))):
            return .send(.delegate(.launchFolderInfoRequested))

        case .stack(.delegate(.browse(.openDownloadsButtonTapped))):
            return .send(.delegate(.openDownloadsButtonTapped))

        case .stack(.delegate(.browse(.goToSharedTab))):
            return .send(.delegate(.goToSharedTab))

        case .stack(.delegate(.browse(.openTrashButtonTapped))):
            return .send(.delegate(.openTrashButtonTapped))

        case let .stack(.delegate(.browse(.uploadRequested(files)))):
            return .send(.delegate(.uploadRequested(files)))

        case .offlineAvailabilityChanged:
            guard state.search.fileSearchResults != nil else { return .none }
            return .send(.search(.computeSearchOnDevice))

        case .stack, .delegate:
            return .none

        default:
            return .none
        }
    }
}
