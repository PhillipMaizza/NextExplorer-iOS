import ComposableArchitecture
import CoreModels
import Foundation

extension BrowseFeature {
    func folderSizesAfterListing(_ state: State) -> Effect<Action> {
        let listing = state.folderSizeListing
        return state.folderSizing.acceptsListing(listing) ? .send(.folderSizes(.listingLoaded(listing))) : .none
    }

    func reduceFolderSizeDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .folderSizeRefreshButtonTapped(id):
            return .send(.folderSizes(.refreshRequested(id, state.folderSizeListing)))

        case let .folderSizes(.delegate(.refreshFailed(message))):
            state.fileActionErrorMessage = message
            return .none

        case let .folderSizes(.delegate(.listingWanted(attempt))):
            return .send(.folderSizes(.load(attempt: attempt, state.folderSizeListing)))

        case .delegate(.directoryContentsChanged):
            // A copy, move or undo into a folder on screen changes its size without reloading the listing.
            let listing = state.folderSizeListing
            return state.folderSizing.loads(listing) ? .send(.folderSizes(.load(attempt: 0, listing))) : .none

        default:
            return .none
        }
    }
}
