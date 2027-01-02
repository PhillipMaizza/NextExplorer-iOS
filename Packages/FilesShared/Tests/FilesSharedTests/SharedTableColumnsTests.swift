#if os(macOS)
    import CoreGraphics
    import DesignSystem
    @testable import FilesShared
    import FilesSupport
    import Testing

    struct SharedTableColumnsTests {
        private typealias Column = SharedTableColumns.Column
        private let wide: CGFloat = 2000
        private let byMeColumns: [Column] = [.audience, .expires, .lastOpened, .downloads]
        private let withMeColumns: [Column] = [.sharer, .expires, .received]

        @Test
        func aWideTableShowsEveryColumnOfItsSegment() {
            let byMe = SharedTableColumns(width: wide, isByMe: true)
            let withMe = SharedTableColumns(width: wide, isByMe: false)

            #expect(byMeColumns.allSatisfy(byMe.shows))
            #expect(![Column.sharer, .received].contains(where: byMe.shows))
            #expect(withMeColumns.allSatisfy(withMe.shows))
            #expect(![Column.audience, .lastOpened, .downloads].contains(where: withMe.shows))
        }

        @Test
        func aNarrowTableKeepsTheNameAndDropsTheLeastUsefulColumnsFirst() {
            let tooNarrow = SharedTableColumns(width: BrowseTableMetrics.nameColumnMinWidth, isByMe: true)
            let expiresOnly = SharedTableColumns(
                width: BrowseTableMetrics.nameColumnMinWidth + DSTableMetrics.columnSpacing + SharedTableMetrics
                    .dateColumnWidth,
                isByMe: true
            )

            #expect(!byMeColumns.contains(where: tooNarrow.shows))
            #expect(expiresOnly.shows(.expires))
            #expect(![Column.audience, .lastOpened, .downloads].contains(where: expiresOnly.shows))
        }
    }
#endif
