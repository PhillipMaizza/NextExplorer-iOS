#if os(macOS)
    import CoreModels
    import DesignSystem
    import SwiftUI

    public struct MacColumnsSkeleton: View {
        public init(columns: @escaping (CGFloat) -> [SkeletonColumn], items: [FileItem]) {
            self.columns = columns

            self.items = items
        }

        public let columns: (CGFloat) -> [SkeletonColumn]
        let items: [FileItem]
        @State private var width = CGFloat.infinity

        public var body: some View {
            Table(items) {
                TableColumnForEach(columns(width)) { column in
                    TableColumn(column.title) { item in
                        cell(column, item)
                    }
                    .width(min: column.minWidth, ideal: nil, max: column.isFixed ? column.minWidth : nil)
                }
            }
            .measuredTableWidth($width)
            .redacted(reason: .placeholder)
            .boardTable()
            .clipped()
            .scrollDisabled(true)
            .backgroundGradient()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }

        @ViewBuilder
        private func cell(_ column: SkeletonColumn, _ item: FileItem) -> some View {
            if let text = column.text {
                placeholder(Text(text(item)))
            } else {
                placeholder(
                    HStack(spacing: .space8) {
                        FileTypeIcon(kind: item.kind)
                            .frame(width: BrowseTableMetrics.tileSize, height: BrowseTableMetrics.tileSize)
                        Text(item.name)
                    }
                    .boardTableCell()
                )
            }
        }

        private func placeholder(_ content: some View) -> some View {
            content
                .foregroundStyle(Color.secondaryDS)
                .redacted(reason: .placeholder)
                .shimmering()
        }
    }

    #Preview("Mac columns skeleton") {
        MacColumnsSkeleton(
            columns: { _ in [
                .name(minWidth: BrowseTableMetrics.nameColumnMinWidth),
                .location(minWidth: BrowseTableMetrics.listLocationColumnMinWidth),
                .size(),
            ] },
            items: BrowseSkeletonView.placeholderItems
        )
        .frame(width: 900, height: 420)
    }
#endif
