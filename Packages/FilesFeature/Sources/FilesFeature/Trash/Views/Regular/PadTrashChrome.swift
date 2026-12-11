#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import Localization
    import SwiftUI

    struct PadTrashChrome: ViewModifier {
        let store: StoreOf<TrashFeature>

        func body(content: Content) -> some View {
            content.modifier(PadSelectChrome(
                isSelecting: store.isSelecting,
                isAllSelected: store.isAllSelected,
                canSelect: !store.items.isEmpty && !store.isBusy,
                isBarShown: store.isSelecting && !store.selectedIDs.isEmpty,
                onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                onSelectAll: { store.send(.selectAllTapped) }
            ) {
                Group {
                    PadSelectionBarItem(L10n.Trash.restore, IconKit.restore) {
                        store.send(.restoreTapped(store.selectedItems))
                    }
                    PadSelectionBarItem(L10n.Trash.restoreTo, IconKit.restoreTo) {
                        store.send(.restoreToTapped(store.selectedItems))
                    }
                    PadSelectionBarItem(L10n.Trash.deletePermanently, IconKit.delete, role: .destructive) {
                        store.send(.deletePermanentlyTapped(store.selectedItems))
                    }
                }
                .disabled(store.isBusy)
            })
        }
    }
#endif
