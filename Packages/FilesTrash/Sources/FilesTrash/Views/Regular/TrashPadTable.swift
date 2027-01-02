#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private typealias Metrics = TrashColumnMetrics

    struct TrashPadTable: View {
        let store: StoreOf<TrashFeature>
        @Binding var width: CGFloat

        private var columns: [RegularTableColumn<TrashSortOption>] {
            let fit = TrashSortOption.fit(
                width: RegularTableMetrics.columnsWidth(in: width, isSelecting: store.isSelecting),
                sortedBy: store.sortOption
            )
            return TrashSortOption.displayOrder
                .filter { $0 == .name || fit.shows($0) }
                .map { RegularTableColumn(
                    id: $0,
                    title: $0.tableTitle,
                    width: Self.width(of: $0),
                    isSortable: true
                ) }
        }

        var body: some View {
            RegularTable(
                items: store.displayedItems,
                columns: columns,
                sortedColumn: store.sortOption,
                sortIndicator: SortIndicator(isAscending: store.sortDirection == .ascending),
                onSort: sort,
                selectedIDs: store.isSelecting ? store.selectedIDs : nil,
                onOpen: { store.send(store.state.tapAction($0)) }
            ) { column, item in
                TrashCell(column: column, item: item, now: store.now, calendar: store.calendar)
            } menu: { item in
                TrashItemMenu(item: item, store: store)
            } swipeActions: { item in
                Button(role: .destructive) { store.send(.deletePermanentlyButtonTapped([item])) } label: {
                    Label { Text(L10n.Trash.deletePermanently) } icon: { MenuIcon.delete.image }
                }
                if item.isAvailable {
                    Button { store.send(.restoreButtonTapped([item])) } label: {
                        Label { Text(L10n.Trash.restore) } icon: { MenuIcon.restore.image }
                    }
                    .tint(Color.accent)
                }
            }
            .measuredTableWidth($width)
            .disabled(store.isBusy)
        }

        private static func width(of column: TrashSortOption) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: Metrics.nameColumnMinWidth)
            case .location: .flexible(min: Metrics.locationColumnMinWidth)
            case .removed: .fixed(Metrics.removedColumnWidth)
            case .deletedBy: .flexible(min: Metrics.deletedByColumnWidth)
            case .deletedOn: .fixed(Metrics.dateColumnWidth)
            case .size: .fixed(Metrics.sizeColumnWidth)
            }
        }

        private func sort(by option: TrashSortOption) {
            let direction = store.sortDirection.afterTapping(option, current: store.sortOption)
            store.send(.sortChanged(option, direction))
        }
    }

    #Preview("iPad table") {
        TrashPadTable(store: TrashPreviewData.trash(), width: .constant(1000))
            .frame(width: 1000, height: 400)
            .regularPalette()
    }

    #Preview("iPad table, portrait, dark") {
        TrashPadTable(store: TrashPreviewData.trash(), width: .constant(680))
            .frame(width: 680, height: 400)
            .regularPalette()
            .preferredColorScheme(.dark)
    }

    #Preview("iPad table, busy") {
        TrashPadTable(store: TrashPreviewData.trash { $0.restore.phase = .inPlace }, width: .constant(1000))
            .frame(width: 1000, height: 400)
            .regularPalette()
    }
#endif
