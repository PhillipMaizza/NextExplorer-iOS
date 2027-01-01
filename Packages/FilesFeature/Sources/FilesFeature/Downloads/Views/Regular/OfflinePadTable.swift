#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import FilesSettings
    import FilesSupport
    import Localization
    import SwiftUI

    struct OfflinePadTable: View {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinned: [OfflinePinnedRootUsage]
        let saved: [LocalDownload]
        var favorites: IdentifiedArrayOf<Favorite> = []
        let onPreview: (LocalDownload) -> Void
        var zoom: PreviewZoomContext?

        @Environment(\.deviceNetwork) private var network
        @State private var width = CGFloat.infinity

        private var columns: [RegularTableColumn<OfflineColumn>] {
            let fit = OfflineColumn.fit(
                width: RegularTableMetrics.columnsWidth(in: width, isSelecting: store.isSelecting),
                sortedBy: OfflineColumn(store.sortOption)
            )
            return OfflineColumn.displayOrder
                .filter { $0 == .name || fit.shows($0) }
                .map { RegularTableColumn(
                    id: $0,
                    title: $0.title,
                    width: Self.width(of: $0),
                    isSortable: $0.sortOption != nil
                ) }
        }

        var body: some View {
            let rows = OfflineTableRow.rows(pinned: pinned, saved: saved)
            RegularTable(
                items: rows,
                columns: columns,
                sortedColumn: OfflineColumn(store.sortOption),
                sortIndicator: SortIndicator(isAscending: store.sortDirection == .ascending),
                onSort: sort,
                selectedIDs: store.state.selectedRowIDs(in: rows),
                inspectedID: store.inspectedRowID,
                onOpen: open
            ) { column, row in
                OfflineCell(
                    column: column,
                    row: row,
                    phase: store.offlineRunPhase,
                    favorites: favorites,
                    serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                    matchedSource: matchedSource(for: row)
                )
            } menu: { row in
                if let root = row.pinned?.root, !root.isDirectory {
                    MenuAction(L10n.Common.share, MenuIcon.systemShare.image) {
                        store.send(.shareButtonTapped(pinnedPaths: [root.path], saved: []))
                    }
                }
                Button { store.send(.tableSelectionChanged([row.id])) } label: {
                    Label { Text(L10n.Browse.actionGetInfo) } icon: { MenuIcon.getInfo.image }
                }
                switch row {
                case let .pinned(usage):
                    MenuAction(L10n.Browse.showInEnclosingFolder, MenuIcon.openLocation.image) {
                        store.send(.enclosingFolderButtonTapped(usage.root))
                    }
                    .disabled(network == .disconnected)
                    if !usage.root.isDirectory {
                        Button { store.send(.pinnedRename(.renameButtonTapped(usage.root))) } label: {
                            Label { Text(L10n.Browse.actionRename) } icon: { MenuIcon.rename.image }
                        }
                    }
                    if usage.root.isDirectory {
                        LaunchFolderMenuButton(
                            toggle: LaunchFolderToggle(isLaunchFolder: store.launchFolder == usage.root.path),
                            onToggle: { store.send(.pinnedLaunchFolderToggleButtonTapped(usage.root)) }
                        )
                    }
                    Button(role: .destructive) { remove(usage) } label: { removeLabel }
                        .tint(Color.red)
                case let .saved(download): store.contextMenu(for: download)
                }
            } swipeActions: { row in
                switch row {
                case let .pinned(usage):
                    Button { remove(usage) } label: { removeLabel }
                        .tint(.negative)
                case let .saved(download):
                    Button { store.send(.savedFile(.deleteButtonTapped(download))) } label: {
                        Label { Text(L10n.Browse.actionRemoveFromOffline) } icon: { IconKit.delete }
                    }
                    .tint(.negative)
                }
            }
            .measuredTableWidth($width)
        }

        func previewZoom(_ zoom: PreviewZoomContext) -> Self {
            var table = self
            table.zoom = zoom
            return table
        }

        private func matchedSource(for row: OfflineTableRow) -> PreviewMatchedSource? {
            switch row {
            case let .pinned(usage): usage.root.isDirectory ? nil : zoom?.source(for: usage.root.path)
            case let .saved(download): zoom?.source(for: download.id)
            }
        }

        private var removeLabel: some View {
            Label { Text(L10n.Common.remove) } icon: { IconKit.delete }
        }

        private func remove(_ usage: OfflinePinnedRootUsage) {
            offlineStore.send(.removeButtonTapped(path: usage.root.path), animation: DSMotion.listDiff)
        }

        private static func width(of column: OfflineColumn) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: BrowseTableMetrics.nameColumnMinWidth)
            case .location: .flexible(min: BrowseTableMetrics.listLocationColumnMinWidth)
            case .size: .fixed(BrowseTableMetrics.sizeColumnWidth)
            }
        }

        private func sort(by column: OfflineColumn) {
            guard let option = column.sortOption else { return }
            store.send(.sortHeaderButtonTapped(option))
        }

        private func open(_ row: OfflineTableRow) {
            if !store.isSelecting, let inspected = store.inspectedRowID, inspected != row.id {
                store.send(.tableSelectionChanged([row.id]))
                return
            }
            switch (row, store.isSelecting) {
            case let (.pinned(usage), true): store.send(.pinnedSelectionToggled(path: usage.root.path))
            case let (.saved(download), true): store.send(.itemSelectionToggled(download.id))
            case let (.pinned(usage), false): store.send(.pinnedItemButtonTapped(usage.root))
            case let (.saved(download), false): onPreview(download)
            }
        }
    }

    @MainActor
    private func padPreview(width: CGFloat) -> some View {
        OfflinePadTable(
            store: Store(initialState: OfflineTabFeature.State()) { OfflineTabFeature() },
            offlineStore: Store(initialState: OfflineManageFeature.State()) { OfflineManageFeature() },
            pinned: OfflinePreviewData.pinned,
            saved: OfflinePreviewData.saved,
            onPreview: { _ in }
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
