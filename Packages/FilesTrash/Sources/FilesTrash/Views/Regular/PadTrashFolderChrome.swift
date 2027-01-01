#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct PadTrashFolderChrome: ViewModifier {
        let store: StoreOf<TrashFolderFeature>
        @Environment(\.isRegularLayout) private var isRegularLayout

        func body(content: Content) -> some View {
            content
                .modifier(PadSelectChrome(
                    isSelecting: store.isSelecting,
                    isAllSelected: store.isAllSelected,
                    canSelect: !store.entries.isEmpty,
                    isBarShown: store.isSelecting && !store.selectedNames.isEmpty,
                    onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                    onSelectAll: { store.send(.selectAllButtonTapped) }
                ) {
                    Group {
                        PadSelectionBarItem(L10n.Trash.restore, IconKit.restore) {
                            store.send(.restoreButtonTapped(store.selectedEntries))
                        }
                        PadSelectionBarItem(L10n.Trash.restoreTo, IconKit.restoreTo) {
                            store.send(.restoreToButtonTapped(store.selectedEntries))
                        }
                    }
                    .disabled(store.restore.isRestoring)
                })
                .navigationBarBackButtonHidden(isRegularLayout && (store.isSelecting || store.canGoUp))
                .toolbar {
                    if isRegularLayout {
                        ToolbarItem(placement: .principal) {
                            Color.clear
                                .frame(width: .zero, height: .zero)
                                .accessibilityHidden(true)
                        }
                        if store.canGoUp, !store.isSelecting {
                            ToolbarItem(placement: .navigation) {
                                Button { store.send(.upButtonTapped) } label: {
                                    Label { Text(L10n.Common.back) } icon: { IconKit.levelUp }
                                }
                                .tint(Color.regularChromeText)
                            }
                        }
                    }
                }
        }
    }
#endif
