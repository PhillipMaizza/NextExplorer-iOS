import CoreGraphics
@testable import FilesSupport
import Testing

struct TableColumnRulesTests {
    struct CursorCase {
        let from: Int?
        let step: Int
        let expected: Int
    }

    @Test(
        "Columns drop by priority, but the sorted one always stays",
        arguments: [
            (CGFloat(400), "", ["a", "b"]),
            (250, "", ["a"]),
            (250, "b", ["b"]),
            (150, "b", ["b"]),
        ]
    )
    func fit(width: CGFloat, sorted: String, expected: [String]) {
        let fit = TableColumnFit(
            width: width,
            nameWidth: 100,
            spacing: 10,
            byPriority: [("a", 100), ("b", 100)],
            sortedBy: sorted
        )

        #expect(["a", "b"].filter(fit.shows) == expected)
    }

    @Test(
        "The arrow keys start at the near end and stop at the last row",
        arguments: [
            CursorCase(from: nil, step: 1, expected: 1),
            CursorCase(from: nil, step: -1, expected: 3),
            CursorCase(from: 1, step: 1, expected: 2),
            CursorCase(from: 3, step: 1, expected: 3),
            CursorCase(from: 1, step: -1, expected: 1),
            CursorCase(from: 9, step: 1, expected: 1),
        ]
    )
    func cursor(_ item: CursorCase) {
        #expect(TableCursor.moved(from: item.from, by: item.step, in: [1, 2, 3]) == item.expected)
    }

    @Test
    func anEmptyListHasNoCursor() {
        #expect(TableCursor.moved(from: nil, by: 1, in: [Int]()) == nil)
    }

    #if os(iOS)
        @Test("The flexible columns share the width the fixed ones leave")
        func flexibleColumns() {
            let layout = TableColumnsLayout(
                widths: [.flexible(min: 100), .flexible(min: 200), .fixed(50)],
                spacing: 10
            )

            #expect(layout.resolvedWidths(in: 670) == [200, 400, 50])
            #expect(layout.resolvedWidths(in: 370) == [100, 200, 50])
        }
    #endif
}
