#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private typealias Metrics = SharedTableMetrics

    struct SharedPadTable: View {
        let store: StoreOf<SharedFeature>
        let segment: SharedFeature.Segment
        @State private var sortOrder: [KeyPathComparator<SharedTableRow>]
        @State private var width = CGFloat.infinity
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

        init(store: StoreOf<SharedFeature>, segment: SharedFeature.Segment) {
            self.store = store
            self.segment = segment
            _sortOrder = State(initialValue: SharedTableColumns.Column.defaultSortOrder(isByMe: segment == .byMe))
        }

        private var sortedColumn: SharedTableColumns.Column? {
            let keyPath = sortOrder.first?.keyPath
            return SharedTableColumns.Column.displayOrder.first { $0.comparator(.forward).keyPath == keyPath }
        }

        var body: some View {
            let model = SharedTableModel(state: store.state, segment: segment)
            let dateFormat = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
            let placeholders = model.isLoading ? SharedSegmentList.placeholderItems : []
            RegularTable(
                items: model.rows(placeholders: placeholders, sortOrder: sortOrder),
                columns: SharedTableColumns(width: width, isByMe: model.isByMe).visible.map {
                    RegularTableColumn(id: $0, title: $0.title, width: Self.width(of: $0), isSortable: true)
                },
                sortedColumn: sortedColumn,
                isAscending: sortOrder.first?.order != .reverse,
                onSort: sort,
                onOpen: { store.send(.detailOpened(segment, $0.item.id)) }
            ) { column, row in
                SharedTableCell(store: store, model: model, column: column, row: row, dateFormat: dateFormat)
            } menu: { _ in
                EmptyView()
            } swipeActions: { _ in
                EmptyView()
            }
            .measuredTableWidth($width)
            .allowsHitTesting(!model.isLoading)
            .accessibilityHidden(model.isLoading)
            .syncRefreshFeedback(errorMessage: model.phase.errorMessage, shouldSignalErrorHaptic: false) {
                await store.send(.refreshRequested).finish()
            }
            .overlay {
                ListStateOverlay(
                    phase: model.listPhase,
                    errorMessage: model.phase.errorMessage,
                    emptyIcon: IconKit.link,
                    emptyMessage: store.state.emptyMessage(for: segment),
                    noResultsMessage: store.state.noResultsMessage(for: segment),
                    pullOffset: 0,
                    guide: model.isByMe ? .sharedByMe : .sharedWithMe,
                    onRetry: { store.send(.refreshRequested) }
                )
            }
            .animation(DSMotion.contentReveal, value: model.listPhase)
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
            .background(Color.macCard)
            .macPalette()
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
