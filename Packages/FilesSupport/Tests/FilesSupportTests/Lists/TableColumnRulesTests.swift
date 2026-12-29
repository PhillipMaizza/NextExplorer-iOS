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
        @Test("A growing column stops at its limit and the flexible one takes the rest")
        func growing() {
            let layout = TableColumnsLayout(
                widths: [.flexible(min: 100), .growing(min: 100, max: 150), .fixed(50)],
                spacing: 10
            )

            #expect(layout.resolvedWidths(in: 600) == [380, 150, 50])
            #expect(layout.resolvedWidths(in: 270) == [100, 100, 50])
        }
    #endif
}
