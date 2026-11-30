#if os(macOS)
    import CoreGraphics
    import DesignSystem
    @testable import FilesFeature
    import Testing

    struct MacBrowseTableColumnsTests {
        private let gap = DSTableMetrics.columnSpacing

        @Test
        func columnsAppearInPriorityOrderAsTheTableWidens() {
            let nameOnly = BrowseTableColumns(width: BrowseTableMetrics.nameColumnMinWidth)
            let withDate = BrowseTableColumns(
                width: BrowseTableMetrics.nameColumnMinWidth + gap + BrowseTableMetrics.dateColumnWidth
            )
            let all = BrowseTableColumns(width: .greatestFiniteMagnitude)

            #expect(!nameOnly.showsDate && !nameOnly.showsSize && !nameOnly.showsKind)
            #expect(withDate.showsDate && !withDate.showsSize && !withDate.showsKind)
            #expect(all.showsDate && all.showsSize && all.showsKind)
        }
    }
#endif
