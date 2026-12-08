#if os(macOS)
    import CoreModels
    import DesignSystem
    import Localization
    import SwiftUI

    /// The table mode stand in while a folder's first page loads: the same columns and widths as
    /// `MacBrowseTableView`, with redacted, shimmering rows, so the loaded table fades in without
    /// a layout jump. Non interactive.
    struct MacBrowseTableSkeleton: View {
        var showsHeaders = true
        @State private var width = CGFloat.infinity

        var body: some View {
            let columns = BrowseTableColumns(width: width)
            Table(BrowseSkeletonView.placeholderItems) {
                TableColumn(L10n.Sort.name) { item in
                    placeholder(
                        HStack(spacing: .space8) {
                            FileTypeIcon(kind: item.kind)
                                .frame(width: BrowseTableMetrics.tileSize, height: BrowseTableMetrics.tileSize)
                            Text(item.name)
                        }
                        .boardTableCell()
                    )
                }
                .width(min: BrowseTableMetrics.nameColumnCompactWidth)
                if columns.showsDate {
                    TableColumn(L10n.Sort.dateModified) { item in
                        placeholder(Text(item.dateModified, format: .dateTime))
                    }
                    .width(BrowseTableMetrics.dateColumnWidth)
                }
                if columns.showsSize {
                    TableColumn(L10n.Sort.size) { item in
                        placeholder(Text(item.size, format: .byteCount(style: .file)))
                    }
                    .width(BrowseTableMetrics.sizeColumnWidth)
                }
                if columns.showsKind {
                    TableColumn(L10n.Sort.kind) { _ in
                        placeholder(Text(verbatim: "MMMM"))
                    }
                    .width(BrowseTableMetrics.kindColumnWidth)
                }
            }
            .measuredTableWidth($width)
            .boardTable(showsHeaders: showsHeaders)
            // The table's scroll view otherwise draws its header material up under the pinned title.
            .clipped()
            .scrollDisabled(true)
            .backgroundGradient()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        /// Redacted and shimmering per cell, as `BrowseSkeletonView` does per row, so the shine
        /// tracks the bars instead of washing over the whole table.
        private func placeholder(_ content: some View) -> some View {
            content
                .foregroundStyle(Color.secondaryDS)
                .redacted(reason: .placeholder)
                .shimmering()
        }
    }

    #Preview("Table skeleton") {
        MacBrowseTableSkeleton()
            .previewCanvas(.window)
    }
#endif
