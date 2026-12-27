import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization

extension FavoritesFeature {
    func reduceStackDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .stack(.delegate(.browse(.tab(request)))):
            return .send(.delegate(.tab(request)))

        case .stack(.delegate(.browse(.openDownloadsButtonTapped))):
            return .send(.delegate(.openDownloadsButtonTapped))

        case .stack(.delegate(.browse(.openTrashButtonTapped))):
            return .send(.delegate(.openTrashButtonTapped))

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
