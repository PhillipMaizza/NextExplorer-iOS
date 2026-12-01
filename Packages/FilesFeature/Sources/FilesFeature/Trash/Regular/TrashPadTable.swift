#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private typealias Metrics = TrashColumnMetrics

    struct TrashPadTable: View {
        let store: StoreOf<TrashFeature>
        @Binding var width: CGFloat
        @Dependency(\.date) private var date
        @Dependency(\.calendar) private var calendar

        private var columns: [RegularTableColumn<TrashColumn>] {
            let fit = TrashColumn.fit(width: width)
            return TrashColumn.displayOrder
                .filter { $0 == .name || fit.shows($0) }
                .map { RegularTableColumn(
                    id: $0,
                    title: $0.title,
                    width: Self.width(of: $0),
                    isSortable: true
                ) }
        }

        var body: some View {
            RegularTable(
                items: store.displayedItems,
                columns: columns,
                sortedColumn: TrashColumn(store.sortOption),
                isAscending: store.sortDirection == .ascending,
                onSort: sort,
                selectedIDs: store.isSelecting ? store.selectedIDs : nil,
                onOpen: { store.send(.itemTapped($0)) }
            ) { column, item in
                TrashCell(column: column, item: item, now: date.now, calendar: calendar)
            } menu: { item in
                TrashItemMenu(item: item, store: store)
            } swipeActions: { item in
                Button(role: .destructive) { store.send(.deletePermanentlyTapped([item])) } label: {
                    Label { Text(L10n.Trash.deletePermanently) } icon: { MenuIcon.delete.image }
                }
                if item.isAvailable {
                    Button { store.send(.restoreTapped([item])) } label: {
                        Label { Text(L10n.Trash.restore) } icon: { MenuIcon.restore.image }
                    }
                    .tint(Color.accent)
                }
            }
            .measuredTableWidth($width)
            .disabled(store.isBusy)
        }

        private static func width(of column: TrashColumn) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: Metrics.nameColumnMinWidth)
            case .location: .flexible(min: Metrics.locationColumnMinWidth)
            case .removed: .flexible(min: Metrics.removedColumnWidth)
            case .deletedBy: .fixed(Metrics.deletedByColumnWidth)
            case .deletedOn: .fixed(Metrics.dateColumnWidth)
            case .size: .fixed(Metrics.sizeColumnWidth)
            }
        }

        private func sort(by column: TrashColumn) {
            let option = column.sortOption
            if option == store.sortOption {
                store.send(.sortDirectionChanged(store.sortDirection == .ascending ? .descending : .ascending))
            } else {
                store.send(.sortOptionChanged(option))
                store.send(.sortDirectionChanged(option.shouldStartDescending ? .descending : .ascending))
            }
        }
    }

    #Preview("iPad table") {
        TrashPadTable(store: TrashPreviewData.trash(), width: .constant(1000))
            .frame(width: 1000, height: 400)
            .macPalette()
    }

    #Preview("iPad table, portrait, dark") {
        TrashPadTable(store: TrashPreviewData.trash(), width: .constant(680))
            .frame(width: 680, height: 400)
            .macPalette()
            .preferredColorScheme(.dark)
    }

    #Preview("iPad table, busy") {
        TrashPadTable(store: TrashPreviewData.trash { $0.restore.phase = .inPlace }, width: .constant(1000))
            .frame(width: 1000, height: 400)
            .macPalette()
    }
#endif
