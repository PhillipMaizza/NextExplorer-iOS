import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// The trash list's toolbar, the one Browse uses: the menu with Select, Sort, the grid or list
/// switch and a red Empty Trash; while selecting, Select All, Cancel and the selection bar.
struct TrashToolbar: ToolbarContent {
    let store: StoreOf<TrashFeature>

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
                SortMenu(
                    options: TrashSortOption.menuOptions,
                    sortOption: store.sortOption,
                    sortDirection: store.sortDirection,
                    onSelectOption: { store.send(.sortChanged($0, store.sortDirection), animation: DSMotion.listChange)
                    },
                    onSelectDirection: { store.send(.sortChanged(store.sortOption, $0), animation: DSMotion.listChange)
                    }
                )
            }
        #endif
    }
}

#if os(iOS)
    #Preview("Toolbar") {
        NavigationStack {
            Color.backgroundPrimary
                .toolbar { TrashToolbar(
                    store: TrashPreviewData.trash()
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
                        }
                    )
                }
        }
        .preferredColorScheme(.dark)
    }
#endif
