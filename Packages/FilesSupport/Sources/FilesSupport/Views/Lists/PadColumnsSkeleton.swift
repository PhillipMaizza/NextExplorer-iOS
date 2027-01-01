#if os(iOS)
    import CoreModels
    import DesignSystem
    import SwiftUI

    public struct PadColumnsSkeleton: View {
        public init(columns: @escaping (CGFloat) -> [SkeletonColumn], items: [FileItem]) {
            self.columns = columns

            self.items = items
        }

        let columns: (CGFloat) -> [SkeletonColumn]
        let items: [FileItem]
        @State private var width = CGFloat.infinity

        public var body: some View {
            let columns = columns(width)
            RegularTable(
                items: items,
                columns: columns.map {
                    RegularTableColumn(
                        id: $0.id,
                        title: $0.title,
                        width: $0.isFixed
                            ? .fixed($0.minWidth)
                            : .flexible(min: $0.minWidth)
                    )
                },
                onOpen: { _ in }
            ) { id, item in
                if let text = columns.first(where: { $0.id == id })?.text {
                    Text(text(item)).lineLimit(1).redacted(reason: .placeholder).shimmering()
                } else {
                    BrowseNameCell(item: item, title: item.name).redacted(reason: .placeholder).shimmering()
                }
            } menu: { _ in
                EmptyView()
            } swipeActions: { _ in
                EmptyView()
            }
            .measuredTableWidth($width)
            .redacted(reason: .placeholder)
            .backgroundGradient()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    #Preview("Pad columns skeleton") {
        PadColumnsSkeleton(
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
