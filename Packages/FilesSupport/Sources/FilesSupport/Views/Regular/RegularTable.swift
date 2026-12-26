import CoreModels
import DesignSystem
import SwiftUI

public enum RegularTableMetrics {
    #if os(macOS)
        public static let columnSpacing = DSTableMetrics.columnSpacing
    #else
        public static let columnSpacing: CGFloat = .space24
    #endif
    static let rowInset: CGFloat = .space8
}

#if os(iOS)
    private enum Metrics {
        static let columnSpacing = RegularTableMetrics.columnSpacing
        static let rowInset = RegularTableMetrics.rowInset
        static let headerHeight: CGFloat = .size40
        static let rowHeight: CGFloat = .size64
        static let dividerHeight: CGFloat = .space16
        static let sortGlyph: CGFloat = .iconXSmall
        static let selectionIndicator: CGFloat = .size20
        static let rowShape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
    }

    public enum RegularTableWidth: Equatable, Sendable {
        case fixed(CGFloat)
        case flexible(min: CGFloat)

        var minimum: CGFloat {
            switch self {
            case let .fixed(width), let .flexible(min: width): width
            }
        }
    }

    public struct RegularTableSection<Item: Identifiable>: Identifiable {
        public init(id: String, items: [Item], header: AnyView) {
            self.id = id

            self.items = items

            self.header = header
        }

        public let id: String
        let items: [Item]
        let header: AnyView
    }

    public struct RegularTableColumn<ID: Hashable>: Identifiable {
        public init(id: ID, title: String, width: RegularTableWidth, isSortable: Bool = false) {
            self.id = id

            self.title = title

            self.width = width

            self.isSortable = isSortable
        }

        public let id: ID
        let title: String
        let width: RegularTableWidth
        var isSortable = false
    }

    struct TableColumnsLayout: Layout {
        let widths: [RegularTableWidth]
        let spacing: CGFloat

        func resolvedWidths(in total: CGFloat) -> [CGFloat] {
            let gaps = spacing * CGFloat(max(widths.count - 1, 0))
            let minimums = widths.reduce(CGFloat.zero) { $0 + $1.minimum }
            let flexibleMinimums = widths.reduce(CGFloat.zero) { sum, width in
                if case let .flexible(min) = width {
                    sum + min
                } else {
                    sum
                }
            }
            let extra = max(.zero, total - gaps - minimums)
            return widths.map { width in
                switch width {
                case let .fixed(value): value
                case let .flexible(min): min + (flexibleMinimums > .zero ? extra * min / flexibleMinimums : .zero)
                }
            }
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
            let total = proposal.width ?? widths.reduce(CGFloat.zero) { $0 + $1.minimum }
            let resolved = resolvedWidths(in: total)
            let height = zip(subviews, resolved).reduce(CGFloat.zero) { tallest, pair in
                max(tallest, pair.0.sizeThatFits(ProposedViewSize(width: pair.1, height: proposal.height)).height)
            }
            return CGSize(width: total, height: height)
        }

        func placeSubviews(in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
            var x = bounds.minX
            for (subview, width) in zip(subviews, resolvedWidths(in: bounds.width)) {
                subview.place(
                    at: CGPoint(x: x, y: bounds.midY),
                    anchor: .leading,
                    proposal: ProposedViewSize(width: width, height: bounds.height)
                )
                x += width + spacing
            }
        }
    }

    public struct RegularTable<Item: Identifiable, Column: Hashable, Cell: View, Menu: View, Swipes: View>: View {
        let items: [Item]
        let columns: [RegularTableColumn<Column>]
        var sortedColumn: Column?
        var sortIndicator = SortIndicator.ascending
        var onSort: (Column) -> Void = { _ in }
        var onMove: ((IndexSet, Int) -> Void)?
        var selectedIDs: Set<Item.ID>?
        var inspectedID: Item.ID?
        var highlightedID: Item.ID?
        var sections: [RegularTableSection<Item>]?
        let onOpen: (Item) -> Void
        @ViewBuilder let cell: (Column, Item) -> Cell
        @ViewBuilder let menu: (Item) -> Menu
        @ViewBuilder let swipeActions: (Item) -> Swipes

        public init(
            items: [Item],
            columns: [RegularTableColumn<Column>],
            sortedColumn: Column? = nil,
            sortIndicator: SortIndicator = SortIndicator.ascending,
            onSort: @escaping (Column) -> Void = { _ in },
            onMove: ((IndexSet, Int) -> Void)? = nil,
            selectedIDs: Set<Item.ID>? = nil,
            inspectedID: Item.ID? = nil,
            highlightedID: Item.ID? = nil,
            sections: [RegularTableSection<Item>]? = nil,
            onOpen: @escaping (Item) -> Void,
            @ViewBuilder cell: @escaping (Column, Item) -> Cell,
            @ViewBuilder menu: @escaping (Item) -> Menu,
            @ViewBuilder swipeActions: @escaping (Item) -> Swipes
        ) {
            self.items = items
            self.columns = columns
            self.sortedColumn = sortedColumn
            self.sortIndicator = sortIndicator
            self.onSort = onSort
            self.onMove = onMove
            self.selectedIDs = selectedIDs
            self.inspectedID = inspectedID
            self.highlightedID = highlightedID
            self.sections = sections
            self.onOpen = onOpen
            self.cell = cell
            self.menu = menu
            self.swipeActions = swipeActions
        }

        private var layout: TableColumnsLayout {
            TableColumnsLayout(widths: columns.map(\.width), spacing: Metrics.columnSpacing)
        }

        private var hasRows: Bool {
            sections.map { $0.contains { !$0.items.isEmpty } } ?? !items.isEmpty
        }

        public var body: some View {
            ScrollViewReader { proxy in
                List {
                    if let sections {
                        ForEach(sections) { section in
                            Section {
                                rows(section.items)
                            } header: {
                                section.header
                                    .padding(.horizontal, Metrics.rowInset)
                            }
                        }
                    } else {
                        rows(items)
                    }
                }
                .scrollHighlightIntoView(proxy, id: highlightedID)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .tint(Color.regularChromeText)
            .environment(\.defaultMinListRowHeight, .zero)
            .safeAreaInset(edge: .top, spacing: .zero) {
                if hasRows {
                    header
                }
            }
        }

        private func rows(_ items: [Item]) -> some View {
            ForEach(items) { item in
                Button { onOpen(item) } label: {
                    HStack(spacing: Metrics.columnSpacing / 2) {
                        if let selectedIDs {
                            DSSelectionIndicator(
                                isSelected: selectedIDs.contains(item.id),
                                size: Metrics.selectionIndicator
                            )
                            .transition(.dsSlide(from: .leading))
                        }
                        layout {
                            ForEach(columns) { column in
                                cell(column.id, item)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .type(.body2(.regular))
                    .frame(minHeight: Metrics.rowHeight)
                    .padding(.horizontal, Metrics.rowInset)
                    .contentShape(Metrics.rowShape)
                }
                .buttonStyle(RegularTableRowStyle(
                    isInspected: item.id == inspectedID,
                    isHighlighted: item.id == highlightedID
                ))
                .contextMenu { menu(item).labelStyle(.titleAndIcon) }
                .swipeActions(edge: .trailing) { swipeActions(item) }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparatorTint(Color.regularLine)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] + Metrics.rowInset }
                .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] - Metrics.rowInset }
            }
            .onMove(perform: onMove)
        }

        private var header: some View {
            HStack(spacing: Metrics.columnSpacing / 2) {
                if selectedIDs != nil {
                    Color.clear
                        .frame(width: Metrics.selectionIndicator)
                }
                headerColumns
            }
            .padding(.horizontal, Metrics.rowInset)
            .frame(height: Metrics.headerHeight)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.regularLine)
                    .frame(height: .borderWidthHairline)
                    .padding(.horizontal, Metrics.rowInset)
            }
            .background(Color.regularCard)
        }

        private var headerColumns: some View {
            layout {
                ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                    headerCell(column)
                        .overlay(alignment: .leading) {
                            if index > 0 {
                                Rectangle()
                                    .fill(Color.regularLine)
                                    .frame(width: .borderWidthHairline, height: Metrics.dividerHeight)
                                    .padding(.leading, -Metrics.columnSpacing / 2)
                                    .accessibilityHidden(true)
                            }
                        }
                }
            }
        }

        @ViewBuilder
        private func headerCell(_ column: RegularTableColumn<Column>) -> some View {
            let isSorted = column.id == sortedColumn
            let indicator = isSorted ? sortIndicator : .none
            let label = HStack(spacing: .space4) {
                Text(column.title)
                    .type(.body2(isSorted ? .semibold : .regular))
                    .foregroundStyle(Color.regularChromeText)
                    .lineLimit(1)
                Spacer(minLength: .zero)
                if let icon = indicator.icon {
                    icon
                        .iconFrame(Metrics.sortGlyph)
                        .foregroundStyle(Color.regularChromeSecondary)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            if column.isSortable {
                Button { onSort(column.id) } label: { label }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSorted ? [.isHeader, .isSelected] : .isHeader)
            } else {
                label
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private struct RegularTableRowStyle: ButtonStyle {
        let isInspected: Bool
        let isHighlighted: Bool

        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .foregroundStyle(Color.regularChromeText)
                .background(Metrics.rowShape.fill(fill(isPressed: configuration.isPressed)))
        }

        private func fill(isPressed: Bool) -> Color {
            if isHighlighted {
                return .accent.opacity(.opacityWash)
            }
            if isInspected {
                return .regularSelection
            }
            return isPressed ? .regularRow : .clear
        }
    }

    private struct PreviewRow: Identifiable {
        let id: Int
        let name: String
        let place: String
        let size: String
    }

    private enum PreviewColumn: Hashable {
        case name, place, size
    }

    private let previewRows = [
        PreviewRow(id: 1, name: "Old Photos", place: SampleName.photos, size: "--"),
        PreviewRow(id: 2, name: "Shared Plan.pdf", place: SampleName.documents, size: "410 KB"),
        PreviewRow(id: 3, name: "Archive 2019.zip", place: "Volume unavailable", size: "83,9 MB"),
    ]

    @MainActor
    private func previewTable(rows: [PreviewRow], sortIndicator: SortIndicator) -> some View {
        RegularTable(
            items: rows,
            columns: [
                RegularTableColumn(id: PreviewColumn.name, title: "Name", width: .flexible(min: 200), isSortable: true),
                RegularTableColumn(id: PreviewColumn.place, title: "Location", width: .flexible(min: 140)),
                RegularTableColumn(id: PreviewColumn.size, title: "Size", width: .fixed(80), isSortable: true),
            ],
            sortedColumn: PreviewColumn.name,
            sortIndicator: sortIndicator,
            onOpen: { _ in }
        ) { column, row in
            switch column {
            case .name: Text(verbatim: row.name)
            case .place: Text(verbatim: row.place).foregroundStyle(Color.regularChromeSecondary)
            case .size: Text(verbatim: row.size).foregroundStyle(Color.regularChromeSecondary)
            }
        } menu: { _ in
            Button(action: {}) { Text(verbatim: "Restore") }
        } swipeActions: { _ in
            Button(action: {}) { Text(verbatim: "Restore") }
        }
        .frame(width: 700, height: 300)
        .background(Color.regularCard)
    }

    #Preview("Table") {
        previewTable(rows: previewRows, sortIndicator: .ascending)
    }

    #Preview("Table, descending, dark") {
        previewTable(rows: previewRows, sortIndicator: .descending)
            .preferredColorScheme(.dark)
    }

    #Preview("Table, empty") {
        previewTable(rows: [], sortIndicator: .ascending)
    }
#endif

public extension View {
    func measuredTableWidth(_ width: Binding<CGFloat>) -> some View {
        frame(minWidth: .zero, maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { width.wrappedValue = $0 }
    }
}
