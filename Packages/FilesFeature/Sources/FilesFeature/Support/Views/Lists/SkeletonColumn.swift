import CoreModels
import DesignSystem
import Localization
import SwiftUI

struct SkeletonColumn: Identifiable {
    enum Kind: Hashable {
        case name, location, size, date, kind, deletedBy, deletedOn, removed
    }

    let id: Kind
    let title: String
    let minWidth: CGFloat
    let isFixed: Bool
    let text: (@MainActor (FileItem) -> String)?

    static let locationText = String(repeating: "M", count: 14)

    static func name(minWidth: CGFloat) -> Self {
        Self(id: .name, title: L10n.Sort.name, minWidth: minWidth, isFixed: false, text: nil)
    }

    static func location(minWidth: CGFloat) -> Self {
        Self(
            id: .location,
            title: L10n.FileInfo.rowLocation,
            minWidth: minWidth,
            isFixed: false,
            text: { _ in locationText }
        )
    }

    static func size() -> Self {
        Self(
            id: .size,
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

    static func fixed(
        _ id: Kind,
        _ title: String,
        _ width: CGFloat,
        text: @escaping @MainActor (FileItem) -> String
    ) -> Self {
        Self(id: id, title: title, minWidth: width, isFixed: true, text: text)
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
