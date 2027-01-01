import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SkeletonColumn: Identifiable {
    let id: String
    let title: String
    let minWidth: CGFloat
    let isFixed: Bool
    let text: (@MainActor (FileItem) -> String)?

    private static let locationText = String(repeating: "M", count: 14)

    private static func name(minWidth: CGFloat) -> Self {
        Self(id: "name", title: L10n.Sort.name, minWidth: minWidth, isFixed: false, text: nil)
    }

    private static func location(minWidth: CGFloat) -> Self {
        Self(
            id: "location",
            title: L10n.FileInfo.rowLocation,
            minWidth: minWidth,
            isFixed: false,
            text: { _ in locationText }
        )
    }

    private static func size() -> Self {
        Self(
            id: "size",
            title: L10n.Sort.size,
            minWidth: BrowseTableMetrics.sizeColumnWidth,
            isFixed: true,
            text: { FileSizeFormat.string($0.size) }
        )
    }

    @MainActor static let folderItems = BrowseSkeletonView.placeholderItems.map {
        FileItem(
            name: $0.name,
            path: $0.path,
            dateModified: $0.dateModified,
            size: $0.size,
            kind: FileItem.directoryKind
        )
    }

    static func search(width _: CGFloat) -> [Self] {
        #if os(macOS)
            let nameWidth = BrowseTableMetrics.nameColumnMinWidth
            let locationWidth = BrowseTableMetrics.listLocationColumnMinWidth
        #else
            let nameWidth = BrowseTableMetrics.searchNameColumnMinWidth
            let locationWidth = BrowseTableMetrics.searchLocationColumnMinWidth
        #endif
        return [name(minWidth: nameWidth), location(minWidth: locationWidth)]
    }

    private static func fixed(
        _ id: String,
        _ title: String,
        _ width: CGFloat,
        text: @escaping @MainActor (FileItem) -> String
    ) -> Self {
        Self(id: id, title: title, minWidth: width, isFixed: true, text: text)
    }

    static func trash(width: CGFloat) -> [Self] {
        let fit = TrashSortOption.fit(width: width)
        return TrashSortOption.displayOrder.filter { $0 == .name || fit.shows($0) }.map { column in
            switch column {
            case .name:
                name(minWidth: TrashColumnMetrics.nameColumnMinWidth)
            case .location:
                Self(
                    id: "location",
                    title: column.title,
                    minWidth: TrashColumnMetrics.locationColumnMinWidth,
                    isFixed: false,
                    text: { _ in locationText }
                )
            case .deletedBy:
                fixed("deletedBy", column.title, TrashColumnMetrics.deletedByColumnWidth) { _ in "MMMMMM" }
            case .deletedOn:
                fixed("deletedOn", column.title, TrashColumnMetrics.dateColumnWidth) {
                    $0.dateModified.formatted(date: .abbreviated, time: .omitted)
                }
            case .removed:
                fixed("removed", column.title, TrashColumnMetrics.removedColumnWidth) { _ in "MMMMMMMM" }
            case .size:
                size()
            }
        }
    }

    static func favorites(width: CGFloat) -> [Self] {
        let fit = FavoriteColumn.fit(width: width)
        return [name(minWidth: BrowseTableMetrics.nameColumnMinWidth)] + (fit.shows(.location)
            ? [location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth)]
            : [])
    }

    static func offline(width: CGFloat) -> [Self] {
        let fit = OfflineColumn.fit(width: width)
        return [name(minWidth: BrowseTableMetrics.nameColumnMinWidth)]
            + (fit.shows(.location) ? [location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth)] : [])
            + (fit.shows(.size) ? [size()] : [])
    }

    static func browse(width: CGFloat) -> [Self] {
        BrowseTableColumns(width: width).visible.map { column in
            switch column {
            case .name:
                name(minWidth: BrowseTableMetrics.nameColumnCompactWidth)
            case .date:
                Self(
                    id: "date",
                    title: column.title,
                    minWidth: BrowseTableMetrics.dateColumnWidth,
                    isFixed: true,
                    text: { $0.dateModified.formatted() }
                )
            case .size:
                size()
            case .kind:
                Self(
                    id: "kind",
                    title: column.title,
                    minWidth: BrowseTableMetrics.kindColumnWidth,
                    isFixed: true,
                    text: { _ in "MMMM" }
                )
            }
        }
    }
}

struct ColumnsTableSkeleton: View {
    let columns: (CGFloat) -> [SkeletonColumn]
    var items = BrowseSkeletonView.placeholderItems

    var body: some View {
        #if os(macOS)
            MacColumnsSkeleton(columns: columns, items: items)
        #else
            PadColumnsSkeleton(columns: columns, items: items)
        #endif
    }
}

#Preview("Favorites columns") {
    ColumnsTableSkeleton(columns: SkeletonColumn.favorites, items: SkeletonColumn.folderItems)
        .frame(width: 900, height: 420)
}

#Preview("Offline columns") {
    ColumnsTableSkeleton(columns: SkeletonColumn.offline)
        .frame(width: 900, height: 420)
}
