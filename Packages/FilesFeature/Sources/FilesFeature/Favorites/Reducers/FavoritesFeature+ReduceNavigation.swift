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

        case .stack(.delegate(.browse(.openDownloadsTapped))):
            return .send(.delegate(.openDownloadsTapped))

        case .stack(.delegate(.browse(.goToSharedTab))):
            return .send(.delegate(.goToSharedTab))

        case .stack(.delegate(.browse(.openTrashTapped))):
            return .send(.delegate(.openTrashTapped))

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
