#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct BrowseSelectionBar: View {
        let store: StoreOf<BrowseFeature>
        let onShareLink: (FileItem) -> Void

        private var availability: SelectionActionsMenu.Availability {
            store.selectionAvailability
        }

        var body: some View {
            PadSelectionBar {
                if availability.canShareKept {
                    PadSelectionBarItem(L10n.PreviewToolbar.share, MenuIcon.systemShare.image) {
                        store.send(.keptShareTapped(store.selectedItems))
                    }
                } else if let single = availability.single, availability.canShare {
                    PadSelectionBarItem(L10n.Browse.actionShare, MenuIcon.shareLink.image) { onShareLink(single) }
                }
                if availability.canTransfer, availability.canMove {
                    PadSelectionBarItem(L10n.Browse.actionMove, MenuIcon.move.image) { store.send(
                        .bulkMoveTapped,
                        animation: DSMotion.listDiff
                    ) }
                }
                if availability.canTransfer {
                    PadSelectionBarItem(L10n.Browse.actionCopy, MenuIcon.copy.image) { store.send(
                        .bulkCopyTapped,
                        animation: DSMotion.listDiff
                    ) }
                }
                if availability.canKeepOffline, let action = availability.offlineAction {
                    PadSelectionBarItem(action.title, action.icon) { store.send(.bulkOfflineTapped) }
                }
                if availability.canDelete {
                    PadSelectionBarItem(L10n.Browse.actionDelete, MenuIcon.delete.image, role: .destructive) {
                        store.send(.bulkDeleteTapped)
                    }
                }
                BrowseSelectionActionsMenu(store: store, onShareLink: onShareLink)
                    .frame(width: PadSelectionBarItem.width)
            }
        }
    }

    #Preview("Selection bar") {
        var state = BrowseFeature.State.preview(items: browsePreviewItems)
        state.isSelecting = true
        state.selectedItemIDs = [browsePreviewItems[1].id, browsePreviewItems[2].id]
        return BrowseSelectionBar(store: Store(initialState: state) { BrowseFeature() }, onShareLink: { _ in })
            .padding()
            .background(Color.macChrome)
            .macPalette()
    }
#endif
