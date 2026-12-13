#if os(macOS)
    import CoreGraphics
    import DesignSystem
    @testable import FilesFeature
    import FilesSupport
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

        @Test
        func eachColumnAppearsExactlyAtItsBoundary() {
            let dateEdge = BrowseTableMetrics.nameColumnMinWidth + gap + BrowseTableMetrics.dateColumnWidth
            let sizeEdge = dateEdge + gap + BrowseTableMetrics.sizeColumnWidth
            let kindEdge = sizeEdge + gap + BrowseTableMetrics.kindColumnWidth

            #expect(!BrowseTableColumns(width: dateEdge - 1).showsDate)
            #expect(BrowseTableColumns(width: dateEdge).showsDate)
            #expect(!BrowseTableColumns(width: sizeEdge - 1).showsSize)
            #expect(BrowseTableColumns(width: sizeEdge).showsSize)
            #expect(!BrowseTableColumns(width: kindEdge - 1).showsKind)
            #expect(BrowseTableColumns(width: kindEdge).showsKind)
        }
    }
#endif
