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
            var effects: [Effect<Action>] = [.send(.stack(.offlineAvailabilityRequested))]
            if state.search.fileSearchResults != nil {
                effects.append(.send(.search(.computeSearchOnDevice)))
            }
            return .merge(effects)

        case .stack, .delegate:
            return .none

        default:
            return .none
        }
    }
}

extension FavoritesFeature.State {
    var stackContext: BrowseStackFeature.State {
        get {
            BrowseStackFeature.State(path: path, forwardStack: forwardStack, serverURL: serverURL, origin: .favorites)
        }
        set {
            path = newValue.path
            forwardStack = newValue.forwardStack
        }
    }
}
