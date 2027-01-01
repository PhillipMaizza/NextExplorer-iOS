#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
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
                onSelectAll: { store.send(.selectAllButtonTapped) }
            ) {
                Group {
                    PadSelectionBarItem(L10n.Trash.restore, IconKit.restore) {
                        store.send(.restoreButtonTapped(store.selectedItems))
                    }
                    PadSelectionBarItem(L10n.Trash.restoreTo, IconKit.restoreTo) {
                        store.send(.restoreToButtonTapped(store.selectedItems))
                    }
                    PadSelectionBarItem(L10n.Trash.deletePermanently, IconKit.delete, role: .destructive) {
                        store.send(.deletePermanentlyButtonTapped(store.selectedItems))
                    }
                }
                .disabled(store.isBusy)
            })
            .transferRingToolbar()
        }
    }
#endif
