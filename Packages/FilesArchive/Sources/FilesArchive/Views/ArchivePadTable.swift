#if os(iOS)
    import AppStorageKeys
    import CoreModels
    import DesignSystem
    import FilesSupport
    import SampleData
    import SwiftUI

    struct ArchivePadTable: View {
        let items: [FileItem]
        let sortOption: SortOption
        let sortDirection: SortDirection
        let openingID: FileItem.ID?
        let onSort: (SortOption) -> Void
        let onOpen: (FileItem) -> Void
        @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue
        @State private var width = CGFloat.infinity

        var body: some View {
            let dateFormat = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
            let sorted = BrowseColumn(sortOption)
            RegularTable(
                items: items,
                columns: BrowseTableColumns(
                    width: RegularTableMetrics.columnsWidth(in: width, isSelecting: false),
                    sortedBy: sorted
                ).visible.map {
                    RegularTableColumn(id: $0, title: $0.title, width: $0.regularWidth, isSortable: true)
                },
                sortedColumn: sorted,
                sortIndicator: SortIndicator(isAscending: sortDirection == .ascending),
                onSort: { onSort($0.sortOption) },
                onOpen: onOpen
            ) { column, item in
                if column == .name {
                    HStack(spacing: .space8) {
                        BrowseNameCell(item: item, title: item.name)
                        if item.id == openingID {
                            DSSpinner(size: .small)
                        }
                    }
                } else {
                    BrowseDetailCell(column: column, item: item, dateFormat: dateFormat)
                }
            } menu: { _ in
                EmptyView()
            } swipeActions: { _ in
                EmptyView()
            }
            .measuredTableWidth($width)
        }
    }

    #Preview("Archive table") {
        ArchivePadTable(
            items: [
                FileItem(
                    name: SampleName.photos,
                    path: "",
                    dateModified: .distantPast,
                    size: 0,
                    kind: FileItem.directoryKind
                ),
                FileItem(name: SampleName.reportPDF, path: "", dateModified: .now, size: 182_000, kind: "pdf"),
            ],
            sortOption: .name,
            sortDirection: .ascending,
            openingID: nil,
            onSort: { _ in },
            onOpen: { _ in }
        )
        .frame(width: 900, height: 420)
        .background(Color.regularCard)
        .regularPalette()
    }
#endif
