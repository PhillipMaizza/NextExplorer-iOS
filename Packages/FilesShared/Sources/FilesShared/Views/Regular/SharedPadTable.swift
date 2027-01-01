#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    private typealias Metrics = SharedTableMetrics

    struct SharedPadTable: View {
        let store: StoreOf<SharedFeature>
        let segment: SharedFeature.Segment
        private static let segmentID = "active"
        @State private var sortOrder: [KeyPathComparator<SharedTableRow>]
        @State private var width = CGFloat.infinity
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

        init(store: StoreOf<SharedFeature>, segment: SharedFeature.Segment) {
            self.store = store
            self.segment = segment
            _sortOrder = State(initialValue: SharedTableColumns.Column.defaultSortOrder(isByMe: segment == .byMe))
        }

        private var sortedColumn: SharedTableColumns.Column? {
            SharedTableColumns.Column.sorted(by: sortOrder)
        }

        var body: some View {
            let model = SharedTableModel(state: store.state, segment: segment)
            let dateFormat = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
            let placeholders = model.isLoading ? SharedSegmentList.placeholderItems : []
            let rows = model.rows(placeholders: placeholders, sortOrder: sortOrder)
            RegularTable(
                items: rows,
                columns: SharedTableColumns(
                    width: RegularTableMetrics.columnsWidth(in: width),
                    isByMe: model.isByMe,
                    sortedBy: sortedColumn
                ).visible.map {
                    RegularTableColumn(id: $0, title: $0.title, width: Self.width(of: $0), isSortable: true)
                },
                sortedColumn: sortedColumn,
                sortIndicator: SortIndicator(isAscending: sortOrder.first?.order != .reverse),
                onSort: sort,
                inspectedID: store.detail.map { .item($0.id) },
                sections: Self.sections(model.sections(of: rows)),
                header: model.isLoading ? .placeholder : .titles,
                onOpen: { store.send(.detailOpened(segment, $0.item.id)) }
            ) { column, row in
                SharedTableCell(
                    model: model,
                    column: column,
                    row: row,
                    dateFormat: dateFormat,
                    onNeedsSize: { store.send(.shareFileNeeded(row.item.shares[0])) }
                )
            } menu: { _ in
                EmptyView()
            } swipeActions: { _ in
                EmptyView()
            }
            .measuredTableWidth($width)
            .allowsHitTesting(!model.isLoading)
            .accessibilityHidden(model.isLoading)
            .sharedListStates(store: store, model: model, segment: segment)
        }

        private static func sections(
            _ rows: (active: [SharedTableRow], expired: [SharedTableRow])
        ) -> [RegularTableSection<SharedTableRow>]? {
            guard !rows.expired.isEmpty else { return nil }
            let expired = RegularTableSection(
                id: L10n.Shared.sectionExpired,
                items: rows.expired,
                header: AnyView(
                    DSFieldLabel(L10n.Shared.sectionExpired)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                )
            )
            guard !rows.active.isEmpty else { return [expired] }
            return [RegularTableSection(id: segmentID, items: rows.active, header: AnyView(EmptyView())), expired]
        }

        private static func width(of column: SharedTableColumns.Column) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: Metrics.nameColumnMinWidth)
            case .sharer: .flexible(min: Metrics.sharerColumnWidth)
            case .audience: .fixed(Metrics.audienceColumnWidth)
            case .downloads: .fixed(Metrics.downloadsColumnWidth)
            case .expires, .lastOpened, .received: .fixed(Metrics.dateColumnWidth)
            }
        }

        private func sort(by column: SharedTableColumns.Column) {
            let order: SortOrder = column == sortedColumn && sortOrder.first?.order == .forward ? .reverse : .forward
            sortOrder = [column.comparator(order)]
        }
    }

    @MainActor
    private func padPreview(
        _ segment: SharedFeature.Segment,
        width: CGFloat = 1000,
        mutate: (inout SharedFeature.State) -> Void = { _ in }
    ) -> some View {
        SharedPadTable(store: sharedPreviewStore(mutate: mutate), segment: segment)
            .frame(width: width, height: 500)
            .background(Color.regularCard)
            .regularPalette()
    }

    #Preview("By me") {
        padPreview(.byMe)
    }

    #Preview("With me, portrait, dark") {
        padPreview(.withMe, width: 680)
            .preferredColorScheme(.dark)
    }

    #Preview("Loading") {
        padPreview(.byMe) { $0.phases[.byMe] = .loading }
    }

    #Preview("Empty") {
        padPreview(.byMe) { $0.byMe = [] }
    }

    #Preview("Error") {
        padPreview(.byMe) {
            $0.byMe = []
            $0.phases[.byMe] = .failed(L10n.EmptyState.loadFailed)
        }
    }
#endif
