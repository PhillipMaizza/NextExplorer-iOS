import ComposableArchitecture
import CoreModels
import DesignSystem
import SwiftUI

struct BrowseSelectionActionsMenu: View {
    let store: StoreOf<BrowseFeature>
    let onShareLink: (FileItem) -> Void

    var body: some View {
        SelectionActionsMenu(availability: store.selectionAvailability) {
            store.send($0, onShareLink: onShareLink)
        }
    }
}

extension StoreOf<BrowseFeature> {
    #if os(iOS)
        func selectionPanelActions(onShareLink: @escaping (FileItem) -> Void) -> [DSPanelAction] {
            guard state.isSelecting, state.hasSelectionOnScreen else { return [] }
            return state.selectionAvailability.panelActions { self.send($0, onShareLink: onShareLink) }
        }
    #endif

    fileprivate func send(_ action: SelectionAction, onShareLink: (FileItem) -> Void) {
        switch action {
        case .getInfo: state.singleSelectedItem.map { _ = send(.inspector(.infoButtonTapped($0))) }
        case .rename: state.singleSelectedItem.map { _ = send(.renameButtonTapped($0)) }
        case .shareLink: state.singleSelectedItem.map(onShareLink)
        case .shareKept: send(.keptShareButtonTapped(state.selectedItems))
        case .copy: send(.bulkCopyButtonTapped, animation: DSMotion.listDiff)
        case .move: send(.bulkMoveButtonTapped, animation: DSMotion.listDiff)
        case .save: send(.bulkDownloadButtonTapped)
        case .offline: send(.bulkOfflineButtonTapped)
        case .favorite: send(.bulkFavoriteButtonTapped)
        case .delete: send(.bulkDeleteButtonTapped)
        }
    }
}

#Preview {
    var state = BrowseFeature.State.preview(items: browsePreviewItems)
    state.isSelecting = true
    state.selectedItemIDs = [browsePreviewItems[1].id]
    return BrowseSelectionActionsMenu(store: Store(initialState: state) { BrowseFeature() }, onShareLink: { _ in })
        .padding()
}
