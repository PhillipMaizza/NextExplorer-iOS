#if os(macOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    private typealias Metrics = SharedTableMetrics

    /// One Shared segment as a Mac outline table grouped by item: an item with several shares opens
    /// to a row per share. Every column sorts, items and their shares alike. Right click and Delete
    /// act on one share you own; With me stays read only, as on iOS and the web.
    struct MacSharedTable: View {
        let store: StoreOf<SharedFeature>
        let segment: SharedFeature.Segment
        @Binding var selection: Set<SharedTableRow.ID>
        @Binding var isPeeking: Bool
        let onOpen: (Share) -> Void
        let onToast: (DSToastMessage) -> Void

        /// Sorted here by the columns: By me by name, With me newest received first.
        @State private var sortOrder: [KeyPathComparator<SharedTableRow>]
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
        @FocusState private var isFocused: Bool
        @State private var width: CGFloat = .zero
        @State private var isSkeletonDue = false

        init(
            store: StoreOf<SharedFeature>,
            segment: SharedFeature.Segment,
            selection: Binding<Set<SharedTableRow.ID>>,
            isPeeking: Binding<Bool>,
            onOpen: @escaping (Share) -> Void,
            onToast: @escaping (DSToastMessage) -> Void
        ) {
            self.store = store
            self.segment = segment
            _selection = selection
            _isPeeking = isPeeking
            self.onOpen = onOpen
            self.onToast = onToast
            _sortOrder = State(initialValue: SharedTableColumns.Column.defaultSortOrder(isByMe: segment == .byMe))
        }

        private var model: SharedTableModel {
            SharedTableModel(state: store.state, segment: segment)
        }

        private var isByMe: Bool {
            segment == .byMe
        }

        private var phase: DataPhase {
            model.phase
        }

        private var listPhase: ListPhase {
            model.listPhase
        }

        private var isLoading: Bool {
            listPhase == .loading
        }

        var body: some View {
            let placeholders = isSkeletonDue ? SharedSegmentList.placeholderItems : []
            let rows = model.rows(placeholders: placeholders, sortOrder: sortOrder)
            table(rows)
                .id(placeholders.isEmpty)
                .boardTable(showsHeaders: !rows.isEmpty)
                .measuredTableWidth($width)
                // The table's scroll view otherwise draws its header material up under the pinned title.
                .clipped()
                .allowsHitTesting(!isLoading)
                .task(id: isLoading) {
                    isSkeletonDue = false
                    guard isLoading else { return }
                    try? await DSMotion.waitForStep(DSMotion.skeletonGraceDuration)
                    guard !Task.isCancelled else { return }
                    isSkeletonDue = true
                }
                // The placeholder rows carry made up names; VoiceOver skips them.
                .accessibilityHidden(isLoading)
                .focused($isFocused)
                .focusEffectDisabled()
                .focusedWhenOnTop($isFocused)
                .onDeleteCommand {
                    if let share = ownShare(for: selection, in: rows) {
                        store.send(.deleteTapped(share))
                    }
                }
                .onChange(of: Self.allIDs(of: rows)) { _, ids in
                    selection.formIntersection(ids)
                }
                .modifier(MacItemPeek(
                    item: selection.count == 1 ? peekItem(for: selection.first, in: rows) : nil,
                    items: rows.compactMap { peekItem(for: $0.id, in: rows) },
                    isPeeking: $isPeeking,
                    serverURL: store.serverURL,
                    shouldShowThumbnails: true,
                    showsHiddenFiles: false,
                    size: { $0.isDirectory || $0.size == .zero ? nil : $0.size },
                    onSelect: { item in
                        guard let row = rows.first(where: { peekItem(for: $0.id, in: rows)?.id == item.id })
                        else { return }
                        selection = [row.id]
                    },
                    showsMore: false,
                    isListFocused: $isFocused,
                    more: { _ in EmptyView() }
                ))
                .syncRefreshFeedback(errorMessage: phase.errorMessage, shouldSignalErrorHaptic: false) {
                    await store.send(.refreshRequested).finish()
                }
                .overlay {
                    ListStateOverlay(
                        phase: listPhase,
                        errorMessage: phase.errorMessage,
                        emptyIcon: IconKit.link,
                        emptyMessage: store.state.emptyMessage(for: segment),
                        noResultsMessage: store.state.noResultsMessage(for: segment),
                        pullOffset: 0,
                        guide: isByMe ? .sharedByMe : .sharedWithMe,
                        onRetry: { store.send(.refreshRequested) }
                    )
                }
                .animation(DSMotion.contentReveal, value: listPhase)
        }

        private func table(_ rows: [SharedTableRow]) -> some View {
            Group {
                if rows.contains(where: { $0.children != nil }) {
                    Table(rows, children: \.children, selection: $selection, sortOrder: $sortOrder) { columns }
                } else {
                    Table(rows, selection: $selection, sortOrder: $sortOrder) { columns }
                }
            }
            .tableContextMenu(selection: selection) { ids in
                if let share = ownShare(for: ids, in: rows) {
                    MacSharedRowMenu(share: share, store: store, onToast: onToast)
                } else if let share = receivedShare(for: ids, in: rows) {
                    MacReceivedShareMenu(share: share, store: store, onOpen: onOpen, onToast: onToast)
                }
            } primaryAction: { ids in
                open(ids, in: rows)
            }
            .openShortcut(isEnabled: isFocused) { open(selection, in: rows) }
            // Escape deselects, which closes the inspector.
            .onExitCommand {
                if store.editPopover != nil {
                    store.send(.editPopoverDismissed)
                } else {
                    selection = []
                }
            }
        }

        @TableColumnBuilder<SharedTableRow, KeyPathComparator<SharedTableRow>>
        private var columns: some TableColumnContent<SharedTableRow, KeyPathComparator<SharedTableRow>> {
            let shown = SharedTableColumns(width: width, isByMe: isByMe)
            TableColumn(L10n.Sort.name, value: \.name) { row in
                cell(.name, row)
                    .boardTableCell()
                    .rowTag(row.id)
            }
            .width(min: BrowseTableMetrics.nameColumnCompactWidth)
            if shown.shows(.audience) {
                TableColumn(L10n.Shared.metaSharedWith, value: \.recipientCount) { cell(.audience, $0) }
                    .width(Metrics.audienceColumnWidth)
            }
            if shown.shows(.sharer) {
                TableColumn(L10n.Shared.metaSharedBy, value: \.sharer) { cell(.sharer, $0) }
                    .width(Metrics.sharerColumnWidth)
            }
            if shown.shows(.expires) {
                TableColumn(L10n.Shared.metaExpires, value: \.expirySortDate) { cell(.expires, $0) }
                    .width(Metrics.dateColumnWidth)
            }
            if shown.shows(.lastOpened) {
                TableColumn(L10n.Shared.metaLastOpened, value: \.lastOpenedSortDate) { cell(.lastOpened, $0) }
                    .width(Metrics.dateColumnWidth)
            }
            if shown.shows(.downloads) {
                TableColumn(L10n.Shared.metaDownloads, value: \.downloadCount) { cell(.downloads, $0) }
                    .width(Metrics.downloadsColumnWidth)
            }
            if shown.shows(.received) {
                TableColumn(L10n.Shared.metaReceived, value: \.createdAt) { cell(.received, $0) }
                    .width(Metrics.dateColumnWidth)
            }
        }

        private func cell(_ column: SharedTableColumns.Column, _ row: SharedTableRow) -> SharedTableCell {
            SharedTableCell(
                store: store,
                model: model,
                column: column,
                row: row,
                dateFormat: DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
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
            guard !isByMe, !isLoading, ids.count == 1, let id = ids.first, let row = Self.row(id, in: rows)
            else { return nil }
            let share = row.share ?? row.item.shares[0]
            return store.state.isExpired(share) ? nil : share
        }

        private func peekItem(for id: SharedTableRow.ID?, in rows: [SharedTableRow]) -> FileItem? {
            guard !isLoading, let id, let row = Self.row(id, in: rows) else { return nil }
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
