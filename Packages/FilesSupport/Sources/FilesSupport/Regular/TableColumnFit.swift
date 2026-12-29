import CoreGraphics

public struct TableColumnFit<Column: Hashable>: Equatable {
    private let shown: Set<Column>

    public init(
        width: CGFloat,
        nameWidth: CGFloat,
        spacing: CGFloat,
        byPriority: [(Column, CGFloat)],
        sortedBy sorted: Column? = nil
    ) {
        var used = nameWidth
        var shown: Set<Column> = []
        let sortedFirst = byPriority.filter { $0.0 == sorted } + byPriority.filter { $0.0 != sorted }
        for (column, columnWidth) in sortedFirst {
            used += spacing + columnWidth
            guard used <= width || column == sorted else { break }
            shown.insert(column)
        }
        self.shown = shown
    }

    public func shows(_ column: Column) -> Bool {
        shown.contains(column)
    }
}
