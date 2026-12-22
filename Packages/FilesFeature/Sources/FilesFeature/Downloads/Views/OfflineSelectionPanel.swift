#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import Localization

    extension OfflineTabView {
        var selectionPanelActions: [DSPanelAction] {
            guard store.isSelecting else { return [] }
            let pinned = store.state.selectedPinnedPaths(among: displayedPinned.map(\.root.path))
            let urls = store.selectedDownloadURLs
            let removal = DSPanelAction(
                OfflineBulkAction.remove.title,
                icon: OfflineBulkAction.remove.icon,
                identifier: AccessibilityIdentifiers.Offline.removeSelection,
                trigger: .run { offlineStore.send(.removeSelectionButtonTapped(paths: pinned)) }
            )
            let share = DSPanelAction(L10n.Common.share, icon: IconKit.share, trigger: .share(urls))
            let delete = DSPanelAction(
                L10n.Common.delete,
                icon: IconKit.delete,
                role: .destructive,
                trigger: .run { store.send(.bulkDeleteButtonTapped) }
            )
            return (pinned.isEmpty ? [] : [removal]) + (urls.isEmpty ? [] : [share, delete])
        }
    }
#endif
