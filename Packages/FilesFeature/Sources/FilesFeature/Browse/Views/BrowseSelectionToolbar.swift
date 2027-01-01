import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

/// Select mode's bottom bar: one menu holding every action for the picked items.
struct BrowseSelectionToolbar: ToolbarContent {
    let store: StoreOf<BrowseFeature>
    let onShareLink: (FileItem) -> Void
    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some ToolbarContent {
        if store.isSelecting, !isRegularLayout {
            #if os(iOS)
                ToolbarItem(placement: .bottomBar) {
                    Spacer()
                }
            #endif
            // One menu holds every action, and only once something is picked.
            if store.hasSelectionOnScreen {
                ToolbarItem(placement: .selectionBar) {
                    BrowseSelectionActionsMenu(store: store, onShareLink: onShareLink)
                }
            }
        }
    }
}

struct BrowseSelectionActionsMenu: View {
    let store: StoreOf<BrowseFeature>
    let onShareLink: (FileItem) -> Void

    var body: some View {
        SelectionActionsMenu(
            availability: store.selectionAvailability,
            onInfo: { store.send(.inspector(.infoButtonTapped($0))) },
            onRename: { store.send(.renameButtonTapped($0)) },
            onShareLink: onShareLink,
            onShareKept: { store.send(.keptShareButtonTapped(store.selectedItems)) },
            onCopy: { store.send(.bulkCopyButtonTapped, animation: DSMotion.listDiff) },
            onMove: { store.send(.bulkMoveButtonTapped, animation: DSMotion.listDiff) },
            onSave: { store.send(.bulkDownloadButtonTapped) },
            onOffline: { store.send(.bulkOfflineButtonTapped) },
            onFavorite: { store.send(.bulkFavoriteButtonTapped) },
            onDelete: { store.send(.bulkDeleteButtonTapped) }
        )
    }
}

#Preview {
    var state = BrowseFeature.State.preview(items: browsePreviewItems)
    state.isSelecting = true
    state.selectedItemIDs = [browsePreviewItems[1].id]
    let store = Store(initialState: state) { BrowseFeature() }
    return NavigationStack {
        Text(verbatim: "")
            .toolbar { BrowseSelectionToolbar(store: store, onShareLink: { _ in }) }
    }
}
