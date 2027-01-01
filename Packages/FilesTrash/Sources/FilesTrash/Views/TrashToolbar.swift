import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// The trash list's toolbar, the one Browse uses: the menu with Select, Sort, the grid or list
/// switch and a red Empty Trash; while selecting, Select All, Cancel and the selection bar.
struct TrashToolbar: ToolbarContent {
    let store: StoreOf<TrashFeature>
    let onSort: () -> Void

    var body: some ToolbarContent {
        #if os(iOS)
            if !store.isSelecting, store.isEnabled, let days = store.retentionDays {
                ToolbarItem(placement: .topBarTrailing) {
                    InfoSheetButton(title: L10n.Trash.title, message: L10n.Trash.subtitle(days))
                }
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
            }
            selectSortToolbar(
                SelectSortState(
                    isSelecting: store.isSelecting,
                    isAllSelected: store.isAllSelected,
                    menuItems: store.items.isEmpty ? [] : store.isBusy ? .sort : [.select, .sort]
                ),
                actions: SelectSortActions(
                    toggleSelectMode: { store.send(.selectModeToggled) },
                    toggleSelectAll: { store.send(.selectAllButtonTapped) }
                ),
                extraMenuItems: {
                    Divider()
                    RemovableMenuButton(title: L10n.Trash.emptyTrash, icon: IconKit.delete, isRemoval: true) {
                        store.send(.emptyTrashButtonTapped)
                    }
                    .disabled(store.items.isEmpty || store.isBusy)
                }
            ) {
                Button(action: onSort) {
                    Label { Text(L10n.Common.sort) } icon: { IconKit.sort }
                }
            }
        #endif
        if store.isSelecting {
            TrashSelectionToolbar(
                isDisabled: store.selectedIDs.isEmpty || store.isBusy,
                onRestore: { store.send(.restoreButtonTapped(store.selectedItems)) },
                onRestoreTo: { store.send(.restoreToButtonTapped(store.selectedItems)) },
                onDelete: { store.send(.deletePermanentlyButtonTapped(store.selectedItems)) }
            )
        }
    }
}

#if os(iOS)
    #Preview("Toolbar") {
        NavigationStack {
            Color.backgroundPrimary
                .toolbar { TrashToolbar(
                    store: TrashPreviewData.trash(),
                    onSort: {}
                ) }
        }
    }

    #Preview("Toolbar, selecting, dark") {
        NavigationStack {
            Color.backgroundPrimary
                .toolbar {
                    TrashToolbar(
                        store: TrashPreviewData.trash {
                            $0.isSelecting = true
                            $0.selectedIDs = ["t1"]
                        },
                        onSort: {}
                    )
                }
        }
        .preferredColorScheme(.dark)
    }
#endif
