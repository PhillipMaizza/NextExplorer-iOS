#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct PadOfflineChrome: ViewModifier {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinnedPaths: [String]

        private var isAllSelected: Bool {
            store.state.isAllSelected(pinnedCount: pinnedPaths.count)
        }

        func body(content: Content) -> some View {
            content.modifier(PadSelectChrome(
                isSelecting: store.isSelecting,
                isAllSelected: isAllSelected,
                canSelect: !store.downloads.isEmpty || !offlineStore.isEmpty,
                isBarShown: store.isSelecting && store.selectedCount > 0,
                onToggle: { store.send(.selectModeToggled, animation: DSMotion.selectModeStep) },
                onSelectAll: {
                    store.send(isAllSelected ? .deselectAllTapped : .selectAllTapped(pinnedPaths: pinnedPaths))
                }
            ) { selectionBar })
        }

        @ViewBuilder
        private var selectionBar: some View {
            let selectedPinned = pinnedPaths.filter(store.selectedPinnedPaths.contains)
            let urls = store.selectedDownloadURLs
            if !selectedPinned.isEmpty {
                PadSelectionBarItem(
                    OfflineBulkAction.remove.title,
                    OfflineBulkAction.remove.icon,
                    role: .destructive
                ) {
                    offlineStore.send(.removeSelectionTapped(paths: selectedPinned))
                }
                .accessibilityIdentifier(AccessibilityIdentifiers.Offline.removeSelection)
            }
            if !urls.isEmpty {
                ShareLink(items: urls) {
                    PadSelectionBarLabel(title: L10n.Common.share, icon: IconKit.share)
                }
                .buttonStyle(.plain)
                PadSelectionBarItem(L10n.Common.delete, IconKit.delete, role: .destructive) {
                    store.send(.bulkDeleteTapped)
                }
            }
        }
    }
#endif
