#if os(macOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import Localization
    import SwiftUI

    /// The Offline tab as a Mac table, matching Favorites and Browse: name, location and size
    /// columns, double click to open a folder or preview a saved file, the row actions on right
    /// click and Delete to remove. The selection is the table's own; there is no select mode on the Mac.
    struct MacOfflineTableView: View {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinned: [OfflinePinnedRootUsage]
        let saved: [LocalDownload]
        var favorites: IdentifiedArrayOf<Favorite> = []
        let onPreview: (LocalDownload) -> Void

        /// The offline run's phase, kept here so the table updates per phase, not per progress tick.
        @State private var phase = OfflineDownloadProgress.Phase.idle
        @Environment(\.macOfflineSelection) private var sharedSelection
        @State private var ownSelection: Set<OfflineTableRow.ID> = []

        private var selectionBinding: Binding<Set<OfflineTableRow.ID>> {
            sharedSelection ?? $ownSelection
        }

        private var selection: Set<OfflineTableRow.ID> {
            get { selectionBinding.wrappedValue }
            nonmutating set { selectionBinding.wrappedValue = newValue }
        }

        @FocusState private var isFocused: Bool
        @State private var isPeeking = false
        @State private var width: CGFloat = .zero
        @Dependency(\.offlineFileStore) private var offlineFileStore

        private var rows: [OfflineTableRow] {
            OfflineTableRow.rows(pinned: pinned, saved: saved)
        }

        var body: some View {
            let rows = rows
            let columns = OfflineColumn.fit(width: width)
            Table(rows, selection: selectionBinding, sortOrder: sortOrder) {
                TableColumn(L10n.Sort.name, value: \.sortName) { row in
                    cell(.name, row)
                        .boardTableCell()
                        .rowTag(row.id)
                }
                .width(min: BrowseTableMetrics.nameColumnMinWidth)
                if columns.shows(.location) {
                    TableColumn(L10n.FileInfo.rowLocation) { cell(.location, $0) }
                        .width(min: OfflineColumnMetrics.locationColumnMinWidth)
                }
                if columns.shows(.size) {
                    TableColumn(L10n.Sort.size, value: \.sortSize) { cell(.size, $0) }
                        .width(BrowseTableMetrics.sizeColumnWidth)
                }
            }
            .tableContextMenu(selection: selection) { ids in
                menu(for: ids)
            } primaryAction: { ids in
                open(ids, in: rows)
            }
            .openShortcut(isEnabled: isFocused) { open(selection, in: rows) }
            .boardTable(showsHeaders: !rows.isEmpty)
            .measuredTableWidth($width)
            // The table's scroll view otherwise draws its header material up under the pinned title.
            .clipped()
            .focused($isFocused)
            .focusEffectDisabled()
            .focusedWhenOnTop($isFocused)
            .onKeyPress(.return) {
                guard selection.count == 1, let row = row(for: selection.first, in: rows) else { return .ignored }
                open(row)
                return .handled
            }
            .onDeleteCommand { remove(selection) }
            .modifier(peek(rows))
            .onOfflinePhaseChange(isInitial: true) { phase = $0 }
            .onChange(of: rows.map(\.id)) { _, ids in
                selection.formIntersection(ids)
            }
        }

        @ViewBuilder
        private func menu(for ids: Set<OfflineTableRow.ID>) -> some View {
            let selected = ids.compactMap { row(for: $0, in: rows) }
            if selected.count == 1, let download = selected.first?.saved {
                DownloadRowContextMenu(store: store, download: download)
            } else if !selected.isEmpty, selected.allSatisfy({ $0.pinned != nil }) {
                if selected.count == 1, let root = selected.first?.pinned?.root, !root.isDirectory {
                    Section {
                        MacLocalFileMenuItems(
                            resolve: offlineFileStore.keptCopy(of: OfflineDownloadsFeature.fileItem(from: root))
                        )
                    }
                }
                Button(role: .destructive) { remove(ids) } label: {
                    Label { Text(L10n.Common.remove) } icon: { MenuIcon.delete.image }
                }
                .tint(.negative)
            } else if !selected.isEmpty, selected.allSatisfy({ $0.saved != nil }) {
                Button(role: .destructive) { remove(ids) } label: {
                    Label { Text(L10n.Common.delete) } icon: { MenuIcon.delete.image }
                }
                .tint(.negative)
            }
        }

        private func cell(_ column: OfflineColumn, _ row: OfflineTableRow) -> OfflineCell {
            OfflineCell(column: column, row: row, phase: phase, favorites: favorites)
        }

        /// The store owns the sort, shared with the phone's sort sheet; a header click only reports it.
        /// Pinned items stay above saved files, each sorted. Date Added has no column, so the table
        /// then shows no sort arrow.
        private var sortOrder: Binding<[KeyPathComparator<OfflineTableRow>]> {
            Binding(
                get: {
                    let order: SortOrder = store.sortDirection == .ascending ? .forward : .reverse
                    return switch store.sortOption {
                    case .name: [KeyPathComparator(\.sortName, order: order)]
                    case .size: [KeyPathComparator(\.sortSize, order: order)]
                    case .dateAdded: []
                    }
                },
                set: { newValue in
                    guard let first = newValue.first else { return }
                    let option: OfflineTabFeature.SortOption = first.keyPath == \OfflineTableRow.sortSize
                        ? .size
                        : .name
                    store.send(.sortOptionChanged(option))
                    store.send(.sortDirectionChanged(first.order == .forward ? .ascending : .descending))
                }
            )
        }

        private func open(_ ids: Set<OfflineTableRow.ID>, in rows: [OfflineTableRow]) {
            if ids.count == 1, let row = row(for: ids.first, in: rows) {
                open(row)
            }
        }

        private func row(for id: OfflineTableRow.ID?, in rows: [OfflineTableRow]) -> OfflineTableRow? {
            rows.first { $0.id == id }
        }

        /// A pinned folder opens in place, a pinned file previews from its kept copy, a saved file previews.
        private func peek(_ rows: [OfflineTableRow]) -> MacItemPeek<EmptyView> {
            let pinnedRows = rows.filter { $0.pinned != nil }
            return MacItemPeek(
                item: selection.count == 1 ? peekItem(for: selection.first, in: rows) : nil,
                items: pinnedRows.compactMap { peekItem(for: $0.id, in: rows) },
                isPeeking: $isPeeking,
                serverURL: store.serverURL,
                shouldShowThumbnails: store.preferences.shouldShowThumbnails,
                showsHiddenFiles: store.preferences.shouldShowHiddenFiles,
                isSavedOffline: { _ in true },
                size: { item in pinned.first { $0.root.path == item.id }?.sizeBytes },
                onSelect: { item in
                    guard let row = pinnedRows.first(where: { $0.pinned?.root.path == item.id }) else { return }
                    selection = [row.id]
                },
                onOpen: { item in
                    guard let row = pinnedRows.first(where: { $0.pinned?.root.path == item.id }) else { return }
                    open(row)
                },
                showsMore: false,
                isListFocused: $isFocused,
                more: { _ in EmptyView() }
            )
        }

        private func peekItem(for id: OfflineTableRow.ID?, in rows: [OfflineTableRow]) -> FileItem? {
            guard let usage = row(for: id, in: rows)?.pinned else { return nil }
            return OfflineDownloadsFeature.fileItem(from: usage.root)
        }

        private func open(_ row: OfflineTableRow) {
            switch row {
            case let .pinned(usage):
                store.send(.pinnedItemTapped(usage.root))
            case let .saved(download):
                onPreview(download)
            }
        }

        /// Pins go through the removal confirmation; one saved file through its own delete
        /// confirmation and several through the bulk one. A selection mixing both does nothing, as
        /// each kind asks its own question and only one can be open at a time.
        private func remove(_ ids: Set<OfflineTableRow.ID>) {
            let selected = ids.compactMap { row(for: $0, in: rows) }
            let paths = selected.compactMap { $0.pinned?.root.path }
            let downloads = selected.compactMap(\.saved)
            guard paths.isEmpty || downloads.isEmpty else { return }
            if !paths.isEmpty {
                offlineStore.send(.removeSelectionTapped(paths: paths), animation: DSMotion.listDiff)
            } else if downloads.count == 1, let download = downloads.first {
                store.send(.deleteTapped(download))
            } else if downloads.count > 1 {
                store.send(.deselectAllTapped)
                for download in downloads {
                    store.send(.itemSelectionToggled(download.id))
                }
                store.send(.bulkDeleteTapped)
            }
        }
    }

    #Preview("Offline table") {
        MacOfflineTableView(
            store: Store(initialState: OfflineTabFeature.State()) { OfflineTabFeature() },
            offlineStore: Store(initialState: OfflineManageFeature.State()) { OfflineManageFeature() },
            pinned: OfflinePreviewData.pinned,
            saved: OfflinePreviewData.saved,
            onPreview: { _ in }
        )
        .previewCanvas(.table)
    }

    #Preview("Pinned only") {
        MacOfflineTableView(
            store: Store(initialState: OfflineTabFeature.State()) { OfflineTabFeature() },
            offlineStore: Store(initialState: OfflineManageFeature.State()) { OfflineManageFeature() },
            pinned: OfflinePreviewData.pinned,
            saved: [],
            onPreview: { _ in }
        )
        .previewCanvas(.table)
    }
#endif
