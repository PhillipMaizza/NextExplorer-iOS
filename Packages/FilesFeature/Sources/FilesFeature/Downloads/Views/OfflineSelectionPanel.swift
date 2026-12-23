#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSettings
    import Localization

    extension OfflineTabView {
        var selectionPanelActions: [DSPanelAction] {
            guard store.isSelecting, store.selectedCount > 0 else { return [] }
            let share = DSPanelAction(
                L10n.Common.share,
                icon: IconKit.share,
                trigger: .run { store.send(selectionShare) }
            )
            let removal = DSPanelAction(
                L10n.Common.remove,
                icon: OfflineBulkAction.remove.icon,
                role: .destructive,
                identifier: AccessibilityIdentifiers.Offline.removeSelection,
                trigger: .run { store.send(.bulkDeleteButtonTapped) }
            )
            return canShareSelection ? [share, removal] : [removal]
        }

        var canShareSelection: Bool {
            store.state.canShareSelection(displayedPinned)
        }

        var selectionShare: OfflineTabFeature.Action {
            store.state.selectionShare(displayedPinned)
        }
    }
#endif
