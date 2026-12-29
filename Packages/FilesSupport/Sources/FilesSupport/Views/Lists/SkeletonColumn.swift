import CoreModels
import DesignSystem
import Localization
import SwiftUI

public struct SkeletonColumn: Identifiable {
    public init(
        id: Kind,
        title: String,
        minWidth: CGFloat,
        maxWidth: CGFloat? = nil,
        isFixed: Bool,
        text: (@MainActor (FileItem) -> String)?
    ) {
        self.id = id
        self.title = title
        self.minWidth = minWidth
        self.maxWidth = maxWidth
        self.isFixed = isFixed
        self.text = text
    }

    public enum Kind: Hashable {
        case name, location, size, date, kind, deletedBy, deletedOn, removed
    }

    public let id: Kind
    let title: String
    let minWidth: CGFloat
    let maxWidth: CGFloat?
    let isFixed: Bool
    let text: (@MainActor (FileItem) -> String)?

    #if os(iOS)
        var regularWidth: RegularTableWidth {
            if let maxWidth {
                return .growing(min: minWidth, max: maxWidth)
            }
            return isFixed ? .fixed(minWidth) : .flexible(min: minWidth)
        }
    #endif

    public static let locationText = String(repeating: "M", count: 14)

    public static func name(minWidth: CGFloat) -> Self {
        Self(id: .name, title: L10n.Sort.name, minWidth: minWidth, isFixed: false, text: nil)
    }

    public static func location(minWidth: CGFloat) -> Self {
        Self(
            id: .location,
            title: L10n.FileInfo.rowLocation,
            minWidth: minWidth,
            isFixed: false,
            text: { _ in locationText }
        )
    }

    public static func size() -> Self {
        Self(
            id: .size,
            title: L10n.Sort.size,
            minWidth: BrowseTableMetrics.sizeColumnWidth,
            isFixed: true,
            text: { FileSizeFormat.string($0.size) }
        )
    }

    @MainActor public static let folderItems = BrowseSkeletonView.placeholderItems.map {
        FileItem(
            name: $0.name,
            path: $0.path,
            dateModified: $0.dateModified,
            size: $0.size,
            kind: FileItem.directoryKind
        )
    }

    public static func search(width _: CGFloat) -> [Self] {
        #if os(macOS)
            let nameWidth = BrowseTableMetrics.nameColumnMinWidth
            let locationWidth = BrowseTableMetrics.listLocationColumnMinWidth
        #else
            let nameWidth = BrowseTableMetrics.searchNameColumnMinWidth
            let locationWidth = BrowseTableMetrics.searchLocationColumnMinWidth
        #endif
        return [name(minWidth: nameWidth), location(minWidth: locationWidth)]
    }

    public static func fixed(
        _ id: Kind,
        _ title: String,
        _ width: CGFloat,
        text: @escaping @MainActor (FileItem) -> String
    ) -> Self {
        Self(id: id, title: title, minWidth: width, isFixed: true, text: text)
    }
}

public struct ColumnsTableSkeleton: View {
    let columns: (CGFloat) -> [SkeletonColumn]
    var items = BrowseSkeletonView.placeholderItems

    public init(
        columns: @escaping (CGFloat) -> [SkeletonColumn],
        items: [FileItem] = BrowseSkeletonView.placeholderItems
    ) {
        self.columns = columns
        self.items = items
    }

    public var body: some View {
        #if os(macOS)
            MacColumnsSkeleton(columns: columns, items: items)
        #else
            PadColumnsSkeleton(columns: columns, items: items)
        #endif
    }
}

#Preview("Columns") {
    ColumnsTableSkeleton(
        columns: { _ in [
            .name(minWidth: BrowseTableMetrics.nameColumnMinWidth),
            .location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth),
            .size(),
        ] },
        items: SkeletonColumn.folderItems
    )
    .frame(width: 900, height: 420)
}
