#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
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

        private var columns: [RegularTableColumn<FavoriteColumn>] {
            let fit = FavoriteColumn.fit(
                width: RegularTableMetrics.columnsWidth(in: width, isSelecting: store.isSelecting),
                sortedBy: sortedColumn
            )
            return FavoriteColumn.displayOrder
                .filter { $0 == .name || fit.shows($0) }
                .map { RegularTableColumn(id: $0, title: $0.title, width: Self.width(of: $0), isSortable: true) }
        }

        var body: some View {
            RegularTable(
                items: store.state.ordered(favorites, by: sortOrder),
                columns: columns,
                sortedColumn: sortedColumn,
                sortIndicator: SortIndicator(isAscending: sortOrder.first?.order != .reverse),
                onSort: sort,
                onMove: store.state.canReorder(under: sortOrder) && !store.isSelecting
                    ? { store.send(.favoritesMoved($0, $1)) }
                    : nil,
                selectedIDs: store.isSelecting ? store.selectedFavoriteIDs : nil,
                inspectedID: favorites.first { $0.path == store.inspector.infoItem?.id }?.id,
                onOpen: open
            ) { column, favorite in
                FavoriteCell(
                    column: column,
                    favorite: favorite,
                    isOffline: store.offlineFavoriteIDs.contains(favorite.id)
                )
            } menu: { favorite in
                store.contextMenu(for: favorite)
            } swipeActions: { favorite in
                Button { store.send(.removeButtonTapped(favorite)) } label: {
                    Label { Text(L10n.Favorites.actionRemoveFromFavorites) } icon: { IconKit.unfavorite }
                }
                .tint(Color.accent)
            }
            .measuredTableWidth($width)
        }

        private static func width(of column: FavoriteColumn) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: BrowseTableMetrics.nameColumnMinWidth)
            case .location: .flexible(min: BrowseTableMetrics.listLocationColumnMinWidth)
            }
        }

        private func open(_ favorite: Favorite) {
            if store.isSelecting {
                store.send(.itemSelectionToggled(favorite.id))
            } else if store.inspector.infoItem != nil, store.inspector.infoItem?.id != favorite.path {
                store.send(.tableSelectionChanged([favorite.id]))
            } else {
                store.send(.rowButtonTapped(favorite))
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
            store: FavoritePreviewData.store(),
            favorites: FavoritePreviewData.favorites
        )
        .frame(width: width, height: 400)
        .background(Color.regularCard)
        .regularPalette()
    }

    #Preview("iPad table") {
        padPreview(width: 1000)
    }

    #Preview("iPad table, portrait, dark") {
        padPreview(width: 520)
            .preferredColorScheme(.dark)
    }
#endif
