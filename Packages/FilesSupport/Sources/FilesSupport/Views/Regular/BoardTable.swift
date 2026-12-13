import DesignSystem
import Localization
import SwiftUI

public enum BoardTableMetrics {
    static let rowHeight: CGFloat = .size48
    public static let cellHeight: CGFloat = rowHeight - .space8
}

public extension View {
    func boardTableCell() -> some View {
        frame(height: BoardTableMetrics.cellHeight)
    }

    func boardTable(showsHeaders: Bool = true) -> some View {
        tableStyle(.inset)
            .tableColumnHeaders(showsHeaders ? .visible : .hidden)
            .scrollContentBackground(.hidden)
            .type(.body2(.regular))
        #if os(macOS)
            .alternatingRowBackgrounds(.disabled)
            .background { MacTableFlatHeader() }
            // Showing the header after rows arrive leaves the scroll inset stale: a new identity redoes it.
            .id(showsHeaders)
        #else
            .tint(Color.regularChromeText)
        #endif
    }
}

private struct PreviewRow: Identifiable {
    let id: Int
    var name: String {
        "Row \(id)"
    }
}

private struct PreviewTable: View {
    @State private var selection: Set<Int> = [2]
    @State private var sortOrder = [KeyPathComparator(\PreviewRow.name)]

    var body: some View {
        Table((1 ... 8).map(PreviewRow.init), selection: $selection, sortOrder: $sortOrder) {
            TableColumn(L10n.Sort.name, value: \.name) { row in Text(row.name).boardTableCell() }
            TableColumn(L10n.Sort.size) { row in Text(verbatim: "\(row.id) KB").foregroundStyle(.secondary) }
                .width(BrowseTableMetrics.sizeColumnWidth)
        }
        .boardTable()
        .padding()
        .frame(width: 520, height: 420)
        .background(Color.regularCard)
    }
}

#Preview("Board table") {
    PreviewTable()
}

#Preview("Board table, dark") {
    PreviewTable()
        .preferredColorScheme(.dark)
}
