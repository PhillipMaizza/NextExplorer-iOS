import CoreModels
import DesignSystem
import SwiftUI
#if os(iOS)
    import GameController
#endif

public enum RegularTableMetrics {
    public static let textMinimumScale: CGFloat = 0.75
    #if os(macOS)
        public static let columnSpacing = DSTableMetrics.columnSpacing
    #else
        public static let columnSpacing: CGFloat = .space24
    #endif
    static let rowInset: CGFloat = .space8

    public static func columnsWidth(in width: CGFloat, isSelecting: Bool = false) -> CGFloat {
        #if os(macOS)
            width
        #else
            width - 2 * rowInset - (isSelecting ? Metrics.selectionIndicator + columnSpacing / 2 : .zero)
        #endif
    }
}

#if os(iOS)
    private enum Metrics {
        static let columnSpacing = RegularTableMetrics.columnSpacing
        static let rowInset = RegularTableMetrics.rowInset
        static let headerHeight: CGFloat = .size40
        static let rowHeight: CGFloat = .size64
        static let dividerHeight: CGFloat = .space16
        static let sortGlyph: CGFloat = .size12
        static let selectionIndicator: CGFloat = .size20
        static let reorderHandle: CGFloat = .size40
        static let rowShape = RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
    }

    public struct RegularTable<Item: Identifiable, Column: Hashable, Cell: View, Menu: View, Swipes: View>: View {
        let items: [Item]
        let columns: [RegularTableColumn<Column>]
        var sortedColumn: Column?
        var sortIndicator = SortIndicator.ascending
        var onSort: (Column) -> Void = { _ in }
        var onMove: ((IndexSet, Int) -> Void)?
        var onCursorMoved: (Item.ID?) -> Void = { _ in }
        var startsFocused = true
        var selectedIDs: Set<Item.ID>?
        var inspectedID: Item.ID?
        var highlightedID: Item.ID?
        var sections: [RegularTableSection<Item>]?
        var headerStyle = RegularTableHeader.titles
        let onOpen: (Item) -> Void
        @ViewBuilder let cell: (Column, Item) -> Cell
        @ViewBuilder let menu: (Item) -> Menu
        @ViewBuilder let swipeActions: (Item) -> Swipes
        @FocusState private var isFocused: Bool
        @State private var cursorID: Item.ID?

        public init(
            items: [Item],
            columns: [RegularTableColumn<Column>],
            sortedColumn: Column? = nil,
            sortIndicator: SortIndicator = SortIndicator.ascending,
            onSort: @escaping (Column) -> Void = { _ in },
            onMove: ((IndexSet, Int) -> Void)? = nil,
            onCursorMoved: @escaping (Item.ID?) -> Void = { _ in },
            startsFocused: Bool = true,
            selectedIDs: Set<Item.ID>? = nil,
            inspectedID: Item.ID? = nil,
            highlightedID: Item.ID? = nil,
            sections: [RegularTableSection<Item>]? = nil,
            header: RegularTableHeader = .titles,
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
            self.onCursorMoved = onCursorMoved
            self.startsFocused = startsFocused
            self.selectedIDs = selectedIDs
            self.inspectedID = inspectedID
            self.highlightedID = highlightedID
            self.sections = sections
            headerStyle = header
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
                .onChange(of: cursorID) { _, id in
                    if let id { proxy.scrollTo(id) }
                    onCursorMoved(id)
                }
            }
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(keys: [.upArrow, .downArrow, .return, .space], action: press)
            .onAppear { isFocused = startsFocused && GCKeyboard.coalesced != nil }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .tint(Color.regularChromeText)
            .environment(\.defaultMinListRowHeight, .zero)
            .environment(\.editMode, .constant(onMove == nil ? .inactive : .active))
            .safeAreaInset(edge: .top, spacing: .zero) {
                if hasRows {
                    header
                }
            }
        }

        private var shownItems: [Item] {
            sections.map { $0.flatMap(\.items) } ?? items
        }

        private func press(_ press: KeyPress) -> KeyPress.Result {
            let items = shownItems
            switch press.key {
            case .upArrow, .downArrow:
                let step = press.key == .downArrow ? 1 : -1
                cursorID = TableCursor.moved(from: cursorID, by: step, in: items.map(\.id))
            default:
                guard let item = items.first(where: { $0.id == cursorID }) else { return .ignored }
                onOpen(item)
            }
            return .handled
        }

        private func isSelected(_ item: Item) -> Bool? {
            selectedIDs?.contains(item.id)
        }

        private func rows(_ items: [Item]) -> some View {
            ForEach(items) { item in
                Button {
                    cursorID = item.id
                    onOpen(item)
                } label: {
                    HStack(spacing: Metrics.columnSpacing / 2) {
                        if let isSelected = isSelected(item) {
                            DSSelectionIndicator(isSelected: isSelected, size: Metrics.selectionIndicator)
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
                    .padding(.vertical, .space8)
                    .frame(minHeight: Metrics.rowHeight)
                    .padding(.horizontal, Metrics.rowInset)
                    .overlay(alignment: .bottom) { rowLine }
                    .contentShape(Metrics.rowShape)
                }
                .buttonStyle(RegularTableRowStyle(
                    isInspected: item.id == inspectedID,
                    isAtCursor: isFocused && item.id == cursorID,
                    isHighlighted: item.id == highlightedID
                ))
                .accessibilityAddTraits(isSelected(item) == true ? .isSelected : [])
                .contextMenu { menu(item).labelStyle(.titleAndIcon) }
                .swipeActions(edge: .trailing) { swipeActions(item) }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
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
            .padding(.trailing, onMove == nil ? .zero : Metrics.reorderHandle)
            .frame(height: Metrics.headerHeight)
            .overlay(alignment: .bottom) { rowLine }
            .background(Color.regularCard)
        }

        private var rowLine: some View {
            Rectangle()
                .fill(Color.regularLine)
                .frame(height: .borderWidthHairline)
                .padding(.horizontal, Metrics.rowInset)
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
                    .minimumScaleFactor(RegularTableMetrics.textMinimumScale)
                    .redacted(reason: headerStyle.redaction)
                Spacer(minLength: .zero)
                if headerStyle == .titles, let icon = indicator.icon {
                    icon
                        .iconFrame(Metrics.sortGlyph)
                        .foregroundStyle(Color.secondaryDS)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            if column.isSortable {
                Button { onSort(column.id) } label: { label }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSorted ? [.isHeader, .isSelected] : .isHeader)
                    .accessibilityValue(indicator.accessibilityValue)
            } else {
                label
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private struct RegularTableRowStyle: ButtonStyle {
        let isInspected: Bool
        let isAtCursor: Bool
        let isHighlighted: Bool

        func makeBody(configuration: Configuration) -> some View {
            RegularTableRowSurface(
                fill: fill(isPressed: configuration.isPressed),
                isAtCursor: isAtCursor
            ) {
                configuration.label
            }
        }

        private func fill(isPressed: Bool) -> Color {
            if isHighlighted {
                return .accent.opacity(.opacityWash)
            }
            if isInspected {
                return .regularSegment
            }
            return isPressed ? .regularRow : .clear
        }
    }

    private struct RegularTableRowSurface<Label: View>: View {
        let fill: Color
        let isAtCursor: Bool
        @ViewBuilder let label: () -> Label
        @State private var isHovered = false

        var body: some View {
            label()
                .foregroundStyle(Color.regularChromeText)
                .background(Metrics.rowShape.fill(isHovered ? Color.regularChromeHover : .clear))
                .background(Metrics.rowShape.fill(fill))
                .overlay {
                    if isAtCursor {
                        Metrics.rowShape.strokeBorder(Color.regularFocusRing, lineWidth: .borderWidthFocused)
                    }
                }
                .onHover { isHovered = $0 }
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
            case .place: Text(verbatim: row.place).foregroundStyle(Color.secondaryDS)
            case .size: Text(verbatim: row.size).foregroundStyle(Color.secondaryDS)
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
