import FilesShareLinks
#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import NXTSwiftUI
    import SwiftUI

    private typealias Metrics = SharedTableMetrics

    /// One Shared segment as a Mac outline table grouped by item: an item with several shares opens
    /// to a row per share. Every column sorts, items and their shares alike. Right click and Delete
    /// act on one share you own; With me stays read only, as on iOS and the web.
    struct MacSharedTable<Peek: ViewModifier>: View {
        let store: StoreOf<SharedFeature>
        let segment: SharedFeature.Segment
        @Binding var selection: Set<SharedTableRow.ID>
        @Binding var isPeeking: Bool
        let onOpen: (Share) -> Void
        let peek: @MainActor (SharedPeekRequest) -> Peek
        let onToast: (DSToastMessage) -> Void

        /// Sorted here by the columns: By me by name, With me newest received first.
        @State private var sortOrder: [KeyPathComparator<SharedTableRow>]
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
        @FocusState private var isFocused: Bool
        @State private var width: CGFloat = .zero
        @State private var loadingStage = LoadingStage.initial

        init(
            store: StoreOf<SharedFeature>,
            segment: SharedFeature.Segment,
            selection: Binding<Set<SharedTableRow.ID>>,
            isPeeking: Binding<Bool>,
            onOpen: @escaping (Share) -> Void,
            peek: @escaping @MainActor (SharedPeekRequest) -> Peek,
            onToast: @escaping (DSToastMessage) -> Void
        ) {
            self.store = store
            self.segment = segment
            _selection = selection
            _isPeeking = isPeeking
            self.onOpen = onOpen
            self.peek = peek
            self.onToast = onToast
            _sortOrder = State(initialValue: SharedTableColumns.Column.defaultSortOrder(isByMe: segment == .byMe))
        }

        private var model: SharedTableModel {
            SharedTableModel(state: store.state, segment: segment)
        }

        private var isByMe: Bool {
            segment == .byMe
        }

        var body: some View {
            let model = model
            let isLoading = model.isLoading
            let placeholders = loadingStage == .due ? SharedSegmentList.placeholderItems : []
            let rows = model.rows(placeholders: placeholders, sortOrder: sortOrder)
            table(rows, model: model)
                .boardTable(showsHeaders: !rows.isEmpty)
                .id(placeholders.isEmpty)
                .measuredTableWidth($width)
                // The table's scroll view otherwise draws its header material up under the pinned title.
                .clipped()
                .allowsHitTesting(!isLoading)
                .trackingLoading($loadingStage, isLoading: isLoading, animation: nil)
                // The placeholder rows carry made up names; VoiceOver skips them.
                .accessibilityHidden(isLoading)
                .focusedWhenOnTop($isFocused)
                .onDeleteCommand {
                    if let share = ownShare(for: selection, in: rows) {
                        store.send(.deleteButtonTapped(share))
                    }
                }
                .onChange(of: Self.allIDs(of: rows)) { _, ids in
                    selection.formIntersection(ids)
                }
                .modifier(peek(SharedPeekRequest(
                    item: selection.count == 1 && !isLoading
                        ? selection.first.flatMap { Self.row($0, in: rows) }.flatMap(peekItem(for:))
                        : nil,
                    items: isLoading ? [] : rows.compactMap(peekItem(for:)),
                    isPeeking: $isPeeking,
                    serverURL: store.serverURL,
                    isListFocused: $isFocused,
                    onSelect: { item in
                        guard let row = rows.first(where: { peekItem(for: $0)?.id == item.id })
                        else { return }
                        selection = [row.id]
                    }
                )))
                .sharedListStates(store: store, model: model, segment: segment)
        }

        private func table(_ rows: [SharedTableRow], model: SharedTableModel) -> some View {
            Group {
                if rows.contains(where: { $0.children != nil }) {
                    Table(rows, children: \.children, selection: $selection, sortOrder: $sortOrder) { columns(model) }
                } else {
                    Table(rows, selection: $selection, sortOrder: $sortOrder) { columns(model) }
                }
            }
            .tableContextMenu(selection: selection) { ids in
                if let share = ownShare(for: ids, in: rows) {
                    MacSharedRowMenu(
                        share: share,
                        serverURL: store.serverURL,
                        onEdit: { store.send(.editButtonTapped(share)) },
                        onDelete: { store.send(.deleteButtonTapped(share)) },
                        onToast: onToast
                    )
                } else if let share = receivedShare(for: ids, in: rows) {
                    MacReceivedShareMenu(
                        share: share,
                        serverURL: store.serverURL,
                        onDownload: { store.send(.downloadButtonTapped(share)) },
                        onOpen: onOpen,
                        onToast: onToast
                    )
                }
            } primaryAction: { ids in
                open(ids, in: rows)
            }
            .openShortcut(isEnabled: isFocused) { open(selection, in: rows) }
            // Escape deselects, which closes the inspector.
            .onExitCommand {
                if case .popover? = store.edit?.presentation {
                    store.send(.editPopoverDismissed)
                } else {
                    selection = []
                }
            }
        }

        @TableColumnBuilder<SharedTableRow, KeyPathComparator<SharedTableRow>>
        private func columns(
            _ model: SharedTableModel
        ) -> some TableColumnContent<SharedTableRow, KeyPathComparator<SharedTableRow>> {
            let shown = SharedTableColumns(width: width, isByMe: isByMe, sortedBy: .sorted(by: sortOrder))
            TableColumn(L10n.Sort.name, value: \.name) { row in
                cell(.name, row, model)
                    .boardTableCell()
                    .rowTag(row.id)
            }
            .width(min: BrowseTableMetrics.nameColumnCompactWidth)
            if shown.shows(.audience) {
                TableColumn(L10n.Shared.metaSharedWith, value: \.recipientCount) { cell(.audience, $0, model) }
                    .width(Metrics.audienceColumnWidth)
            }
            if shown.shows(.sharer) {
                TableColumn(L10n.Shared.metaSharedBy, value: \.sharer) { cell(.sharer, $0, model) }
                    .width(Metrics.sharerColumnWidth)
            }
            if shown.shows(.expires) {
                TableColumn(L10n.Shared.metaExpires, value: \.expirySortDate) { cell(.expires, $0, model) }
                    .width(Metrics.dateColumnWidth)
            }
            if shown.shows(.lastOpened) {
                TableColumn(L10n.Shared.metaLastOpened, value: \.lastOpenedSortDate) { cell(.lastOpened, $0, model) }
                    .width(Metrics.dateColumnWidth)
            }
            if shown.shows(.downloads) {
                TableColumn(L10n.Shared.metaDownloads, value: \.downloadCount) { cell(.downloads, $0, model) }
                    .width(Metrics.downloadsColumnWidth)
            }
            if shown.shows(.received) {
                TableColumn(L10n.Shared.metaReceived, value: \.createdAt) { cell(.received, $0, model) }
                    .width(Metrics.dateColumnWidth)
            }
        }

        private func cell(
            _ column: SharedTableColumns.Column, _ row: SharedTableRow, _ model: SharedTableModel
        ) -> SharedTableCell {
            SharedTableCell(
                model: model,
                column: column,
                row: row,
                dateFormat: DateDisplayFormat(rawValue: dateFormatRaw) ?? .system,
                onNeedsSize: { store.send(.shareFileNeeded(row.item.shares[0])) }
            )
        }

        /// Nil while that share's delete is in flight, so it cannot be deleted or edited twice.
        private func ownShare(for ids: Set<SharedTableRow.ID>, in rows: [SharedTableRow]) -> Share? {
            guard isByMe, ids.count == 1, let id = ids.first,
                  let share = Self.row(id, in: rows)?.share, !store.deletingIDs.contains(share.id)
            else { return nil }
            return share
        }

        private func open(_ ids: Set<SharedTableRow.ID>, in rows: [SharedTableRow]) {
            if let share = receivedShare(for: ids, in: rows) {
                onOpen(share)
            }
        }

        private func receivedShare(for ids: Set<SharedTableRow.ID>, in rows: [SharedTableRow]) -> Share? {
            guard !isByMe, store.state.listPhase(for: segment) != .loading, ids.count == 1, let id = ids.first,
                  let row = Self.row(
                      id,
                      in: rows
                  )
            else { return nil }
            let share = row.share ?? row.item.shares[0]
            return store.state.isExpired(share) ? nil : share
        }

        private func peekItem(for row: SharedTableRow) -> FileItem? {
            let share = row.item.shares[0]
            guard isByMe else { return store.state.isExpired(share) ? nil : share.receivedFileItem }
            return store.shareFiles[share.id] ?? share.item()
        }

        private static func row(_ id: SharedTableRow.ID, in rows: [SharedTableRow]) -> SharedTableRow? {
            rows.lazy.compactMap { $0.id == id ? $0 : $0.children?.first { $0.id == id } }.first
        }

        private static func allIDs(of rows: [SharedTableRow]) -> [SharedTableRow.ID] {
            rows.flatMap { [$0.id] + ($0.children?.map(\.id) ?? []) }
        }
    }

    @MainActor
    private func tablePreview(
        _ segment: SharedFeature.Segment,
        mutate: (inout SharedFeature.State) -> Void = { _ in }
    ) -> some View {
        sharedPanePreview(segment, mutate: mutate) {
            MacSharedTable(
                store: $0,
                segment: segment,
                selection: .constant([]),
                isPeeking: .constant(false),
                onOpen: { _ in },
                peek: { _ in EmptyModifier() },
                onToast: { _ in }
            )
        }
        .previewCanvas(.table)
    }

    #Preview("Table: by me") {
        tablePreview(.byMe)
    }

    #Preview("Table: by me, dark") {
        tablePreview(.byMe)
            .preferredColorScheme(.dark)
    }

    #Preview("Table: with me") {
        tablePreview(.withMe)
    }

    #Preview("Table: loading") {
        tablePreview(.byMe) { $0.phases[.byMe] = .loading }
    }

    #Preview("Table: empty") {
        tablePreview(.byMe) { $0.byMe = [] }
    }

    #Preview("Table: error") {
        tablePreview(.byMe) {
            $0.byMe = []
            $0.phases[.byMe] = .failed(L10n.EmptyState.loadFailed)
        }
    }

    #Preview("Table: no search results") {
        tablePreview(.byMe) { $0.searchQuery = "zzzznomatch" }
    }
#endif
