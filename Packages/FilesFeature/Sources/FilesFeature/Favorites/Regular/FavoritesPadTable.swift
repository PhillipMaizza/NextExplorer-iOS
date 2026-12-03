#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    struct FavoritesPadTable: View {
        let store: StoreOf<FavoritesFeature>
        let favorites: [Favorite]
        @State private var sortOrder: [KeyPathComparator<Favorite>] = []
        @State private var width = CGFloat.infinity

        private var sortedColumn: FavoriteColumn? {
            let keyPath = sortOrder.first?.keyPath
            return FavoriteColumn.displayOrder.first { $0.comparator.keyPath == keyPath }
        }

        private var canReorder: Bool {
            sortOrder.isEmpty && store.canReorder
        }

        private var columns: [RegularTableColumn<FavoriteColumn>] {
            let fit = FavoriteColumn.fit(width: width)
            return FavoriteColumn.displayOrder
                .filter { $0 == .name || fit.shows($0) }
                .map { RegularTableColumn(id: $0, title: $0.title, width: Self.width(of: $0), isSortable: true) }
        }

        var body: some View {
            RegularTable(
                items: sortOrder.isEmpty ? favorites : favorites.sorted(using: sortOrder),
                columns: columns,
                sortedColumn: sortedColumn,
                sortIndicator: SortIndicator(isAscending: sortOrder.first?.order != .reverse),
                onSort: sort,
                onMove: canReorder && !store.isSelecting ? { store.send(.favoritesMoved($0, $1)) } : nil,
                selectedIDs: store.isSelecting ? store.selectedFavoriteIDs : nil,
                inspectedID: favorites.first { $0.path == store.infoItem?.id }?.id,
                onOpen: open
            ) { column, favorite in
                FavoriteCell(
                    column: column,
                    favorite: favorite,
                    isOffline: store.offlineFavoriteIDs.contains(favorite.id)
                )
            } menu: { favorite in
                FavoriteRowContextMenu(store: store, favorite: favorite)
            } swipeActions: { favorite in
                Button { store.send(.removeTapped(favorite)) } label: {
                    Label { Text(L10n.Favorites.actionRemoveFromFavorites) } icon: { IconKit.unfavorite }
                }
                .tint(Color.accent)
            }
            .measuredTableWidth($width)
        }

        private static func width(of column: FavoriteColumn) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: BrowseTableMetrics.nameColumnMinWidth)
            case .location: .flexible(min: FavoriteColumnMetrics.locationColumnMinWidth)
            }
        }

        private func open(_ favorite: Favorite) {
            if store.isSelecting {
                store.send(.itemSelectionToggled(favorite.id))
            } else if store.infoItem != nil, store.infoItem?.id != favorite.path {
                store.send(.tableSelectionChanged([favorite.id]))
            } else {
                store.send(.rowTapped(favorite))
            }
        }

        private func sort(by column: FavoriteColumn) {
            var comparator = column.comparator
            comparator.order = column == sortedColumn && sortOrder.first?.order == .forward ? .reverse : .forward
            sortOrder = [comparator]
        }
    }

    @MainActor
    private func padPreview(width: CGFloat) -> some View {
        FavoritesPadTable(
            store: Store(
                initialState: FavoritesFeature.State(
                    serverURL: URL(string: "https://nextexplorer.example.com") ?? URL(fileURLWithPath: "/")
                )
            ) { FavoritesFeature() },
            favorites: FavoritePreviewData.favorites
        )
        .frame(width: width, height: 400)
        .background(Color.macCard)
        .macPalette()
    }

    #Preview("iPad table") {
        padPreview(width: 1000)
    }

    #Preview("iPad table, portrait, dark") {
        padPreview(width: 520)
            .preferredColorScheme(.dark)
    }
#endif
