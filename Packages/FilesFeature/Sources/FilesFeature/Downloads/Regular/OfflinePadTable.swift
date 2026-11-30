#if os(iOS)
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesClient
    import Localization
    import SwiftUI

    struct OfflinePadTable: View {
        let store: StoreOf<OfflineTabFeature>
        let offlineStore: StoreOf<OfflineManageFeature>
        let pinned: [OfflinePinnedRootUsage]
        let saved: [LocalDownload]
        var favorites: IdentifiedArrayOf<Favorite> = []
        let onPreview: (LocalDownload) -> Void

        @State private var phase = OfflineDownloadProgress.Phase.idle
        @State private var width = CGFloat.infinity

        private var columns: [RegularTableColumn<OfflineColumn>] {
            let fit = OfflineColumn.fit(width: width)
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
            RegularTable(
                items: OfflineTableRow.rows(pinned: pinned, saved: saved),
                columns: columns,
                sortedColumn: OfflineColumn(store.sortOption),
                isAscending: store.sortDirection == .ascending,
                onSort: sort,
                onOpen: open
            ) { column, row in
                OfflineCell(column: column, row: row, phase: phase, favorites: favorites)
            } menu: { row in
                switch row {
                case let .pinned(usage): removeButton(usage)
                case let .saved(download): DownloadRowContextMenu(store: store, download: download)
                }
            } swipeActions: { row in
                switch row {
                case let .pinned(usage):
                    removeButton(usage)
                case let .saved(download):
                    Button { store.send(.deleteTapped(download)) } label: {
                        Label { Text(L10n.Common.delete) } icon: { IconKit.delete }
                    }
                    .tint(.negative)
                }
            }
            .measuredTableWidth($width)
            .onOfflinePhaseChange(isInitial: true) { phase = $0 }
        }

        private func removeButton(_ usage: OfflinePinnedRootUsage) -> some View {
            Button {
                offlineStore.send(.removeTapped(path: usage.root.path), animation: DSMotion.listDiff)
            } label: {
                Label { Text(L10n.Common.remove) } icon: { IconKit.delete }
            }
            .tint(.negative)
        }

        private static func width(of column: OfflineColumn) -> RegularTableWidth {
            switch column {
            case .name: .flexible(min: BrowseTableMetrics.nameColumnMinWidth)
            case .location: .flexible(min: OfflineColumnMetrics.locationColumnMinWidth)
            case .size: .fixed(BrowseTableMetrics.sizeColumnWidth)
            }
        }

        private func sort(by column: OfflineColumn) {
            guard let option = column.sortOption else { return }
            if option == store.sortOption {
                store.send(.sortDirectionChanged(store.sortDirection == .ascending ? .descending : .ascending))
            } else {
                store.send(.sortOptionChanged(option))
                store.send(.sortDirectionChanged(.ascending))
            }
        }

        private func open(_ row: OfflineTableRow) {
            switch row {
            case let .pinned(usage): store.send(.pinnedItemTapped(usage.root))
            case let .saved(download): onPreview(download)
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
