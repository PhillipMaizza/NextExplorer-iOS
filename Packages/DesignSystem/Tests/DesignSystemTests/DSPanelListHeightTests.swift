#if os(iOS)
    @testable import DesignSystem
    import SwiftUI
    import Testing

    @Suite("Selection panel height")
    struct DSPanelListHeightTests {
        @Test("A list that fits shows whole, a longer one ends in the middle of a row", arguments: [
            (CGFloat(200), 3, CGFloat(200)),
            (CGFloat(632), 10, CGFloat(286)),
            (CGFloat(632), 0, CGFloat(632)),
        ])
        func shown(content: CGFloat, rows: Int, expected: CGFloat) {
            #expect(DSPanelListHeight.shown(content: content, rows: rows, limit: 320) == expected)
        }
    }
#endif
