#if os(iOS)
    import AppStorageKeys
    import ComposableArchitecture
    import CoreModels
    import DesignSystem
    import FilesSupport
    import Localization
    import SwiftUI

    struct BrowsePadTable<FileActions: View>: View {
        let store: StoreOf<BrowseFeature>
        let source: PreviewZoomContext
        let onOpen: (FileItem) -> Void
        @ViewBuilder let fileActions: (FileItem) -> FileActions

        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
        @State private var width = CGFloat.infinity
        @State private var cursorID: FileItem.ID?

        private var rows: [FileItem] {
            (store.shouldShowPersonalSpace ? [.personalSpaceRow] : []) + Array(store.displayedItems)
        }

        var body: some View {
            let dateFormat = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
            RegularTable(
                items: rows,
                columns: BrowseTableColumns(
                    width: RegularTableMetrics.columnsWidth(in: width, isSelecting: store.isSelecting),
                    sortedBy: BrowseColumn(store.sortOption)
                ).visible.map {
                    RegularTableColumn(id: $0, title: $0.title, width: $0.regularWidth, isSortable: true)
                },
                sortedColumn: BrowseColumn(store.sortOption),
                sortIndicator: SortIndicator(isAscending: store.sortDirection == .ascending),
                onSort: sort,
                onCursorMoved: { cursorID = $0 },
                selectedIDs: store.isSelecting ? store.selectedItemIDs : nil,
                inspectedID: store.infoItem?.id,
                highlightedID: store.highlightedItemID,
                onOpen: open
            ) { column, item in
                Group {
                    if column == .name {
                        nameCell(item)
                    } else {
                        BrowseDetailCell(
                            column: column,
                            item: item,
                            isPersonalSpace: isPersonalSpace(item),
                            folderSize: store.folderSizes[item.id],
                            dateFormat: dateFormat
                        )
                    }
                }
                .opacity(isCut(item) ? BrowseTableMetrics.cutRowOpacity : 1)
            } menu: { item in
                if !isPersonalSpace(item) {
                    fileActions(item)
                }
            } swipeActions: { item in
                if !isPersonalSpace(item) {
                    BrowseQuickActionButtons(actions: BrowseQuickAction.actions(for: item, store: store), style: .swipe)
                }
            }
            .measuredTableWidth($width)
            .modifier(PadItemCommands(store: store, cursorID: cursorID, onOpen: open))
        }

        private func nameCell(_ item: FileItem) -> some View {
            BrowseNameCell(
                item: item,
                title: isPersonalSpace(item) ? L10n.Browse.myFiles : item.name,
                glyph: isPersonalSpace(item) ? IconKit.person : IconKit.folderFill,
                serverURL: store.preferences.shouldShowThumbnails ? store.serverURL : nil,
                isCut: isCut(item),
                isLaunchFolder: item.id == store.launchFolder,
                isOffline: store.offlineItemIDs.contains(item.id),
                isFavorite: store.favoritePaths.contains(item.id),
                matchedSource: source.source(for: item.id)
            )
        }

        private func isPersonalSpace(_ item: FileItem) -> Bool {
            store.shouldShowPersonalSpace && item.id == FileItem.personalSpaceRow.id
        }

        private func isCut(_ item: FileItem) -> Bool {
            store.clipboard?.cutItemPaths.contains(item.id) == true
        }

        private func open(_ item: FileItem) {
            if store.isSelecting {
                guard !isPersonalSpace(item) else { return }
                store.send(.itemSelectionToggled(item.id))
            } else if isPersonalSpace(item) {
                store.send(.personalSpaceButtonTapped)
            } else if store.isInspectorOpen, store.infoItem?.id != item.id {
                store.send(.inspector(.infoButtonTapped(item)))
            } else {
                onOpen(item)
            }
        }

        private func sort(by column: BrowseColumn) {
            let option = column.sortOption
            let isFlip = option == store.sortOption && store.sortDirection == .ascending
            store.send(.sortChanged(option, isFlip ? .descending : .ascending))
        }
    }

    private struct PadTablePreview: View {
        let width: CGFloat
        var highlightedItemID: FileItem.ID?
        @Namespace private var namespace

        private var state: BrowseFeature.State {
            var state = BrowseFeature.State.preview(items: browsePreviewItems)
            state.highlightedItemID = highlightedItemID
            return state
        }

        var body: some View {
            BrowsePadTable(
                store: Store(initialState: state) { BrowseFeature() },
                source: PreviewZoomContext(namespace: namespace, visibility: PreviewSourceVisibility()),
                onOpen: { _ in },
                fileActions: { _ in EmptyView() }
            )
            .frame(width: width, height: 500)
            .background(Color.regularCard)
            .regularPalette()
        }
    }

    #Preview("iPad table") {
        PadTablePreview(width: 1000)
    }

    #Preview("iPad table, shown from its enclosing folder") {
        PadTablePreview(width: 1000, highlightedItemID: browsePreviewItems[1].id)
    }

    #Preview("iPad table, portrait, dark") {
        PadTablePreview(width: 620)
            .preferredColorScheme(.dark)
    }
#endif
