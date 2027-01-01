#if os(iOS)
    import ComposableArchitecture
    import DesignSystem
    import FilesSettings
    import Localization

    extension StoreOf<FavoritesFeature> {
        var selectionPanelActions: [DSPanelAction] {
            guard state.isSelecting, !state.selectedFavoriteIDs.isEmpty, state.canActOnSelection else { return [] }
            let offline = state.selectedOfflineAction ?? .add
            let keep = DSPanelAction(
                offline == .add ? L10n.Offline.keepOffline : offline.title,
                accessibilityTitle: offline.title,
                icon: offline.icon,
                isEnabled: state.selectedOfflineAction != nil,
                trigger: .run { self.send(.bulkOfflineButtonTapped) }
            )
            guard state.dataSource == .live else { return [keep] }
            return [keep, DSPanelAction(
                L10n.Favorites.unfavorite,
                accessibilityTitle: L10n.Favorites.actionRemoveFromFavorites,
                icon: IconKit.unfavorite,
                role: .destructive,
                trigger: .run { self.send(.bulkRemoveButtonTapped) }
            )]
        }
    }
#endif
