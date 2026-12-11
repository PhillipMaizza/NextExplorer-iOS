import ComposableArchitecture
import CoreModels
import Foundation

extension BrowseFeature {
    func rememberFolderSizeMode(_ state: inout State, _ mode: FolderSizeMode) -> Effect<Action> {
        BrowseFolderSizesFeature().remember(mode, state: &state.folderSizesContext).map(Action.folderSizes)
    }

    func loadFolderSizes(_ state: State) -> Effect<Action> {
        BrowseFolderSizesFeature().load(state.folderSizesContext).map(Action.folderSizes)
    }

    func folderSizesAfterListing(_ state: inout State) -> Effect<Action> {
        BrowseFolderSizesFeature().listingLoaded(&state.folderSizesContext).map(Action.folderSizes)
    }

    func reduceFolderSizeDelegates(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case let .folderSizes(.delegate(.refreshFailed(message))):
            state.fileActionErrorMessage = message
            return .none

        case .delegate(.directoryContentsChanged):
            // A copy, move or undo into a folder on screen changes its size without reloading the listing.
            return loadFolderSizes(state)

        default:
            return .none
        }
    }
}
