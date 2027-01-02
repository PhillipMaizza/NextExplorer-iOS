#if os(macOS)
    import AppKit
    @testable import FilesSupport
    import Localization
    import Testing

    struct MacTableFlatHeaderTests {
        private static let column = NSRect(x: 200, y: 0, width: 100, height: 28)

        @Test("A column title stays inside its column, and starts at its leading edge", arguments: [
            (CGFloat(40), false, false, CGFloat(208), CGFloat(40)),
            (40, false, true, 252, 40),
            (150, false, false, 208, 84),
            (150, false, true, 208, 84),
            (150, true, false, 208, 65),
            (150, true, true, 227, 65),
        ])
        func titleStaysInItsColumn(text: CGFloat, hasArrow: Bool, isMirrored: Bool, x: CGFloat, width: CGFloat) {
            let frame = MacTableFlatHeader.titleFrame(
                for: NSSize(width: text, height: 16), in: Self.column, hasArrow: hasArrow, isMirrored: isMirrored
            )
            #expect(frame == NSRect(x: x, y: 6, width: width, height: 16))
        }

        @Test(
            "A sorted column shows its whole title in every language",
            arguments: LocalizationOverride.supportedLanguages,
            [
                (BrowseColumn.date, BrowseTableMetrics.dateColumnWidth),
                (.size, BrowseTableMetrics.sizeColumnWidth),
                (.kind, BrowseTableMetrics.kindColumnWidth),
            ]
        )
        @MainActor
        func sortedTitlesFit(language: String, column: (BrowseColumn, CGFloat)) {
            let title = LocalizationOverride.withLanguage(language) { column.0.title }
            let header = NSTableHeaderCell(textCell: title).attributedStringValue
            let frame = NSRect(x: 0, y: 0, width: column.1, height: 28)
            let shown = MacTableFlatHeader.fitted(header, in: frame, hasArrow: true)
            let room = MacTableFlatHeader.titleFrame(for: shown.size(), in: frame, hasArrow: true, isMirrored: false)
            #expect(shown.size().width <= room.width, "\(title)")
        }

        @Test("An empty title stays empty")
        func emptyTitle() {
            let shown = MacTableFlatHeader.fitted(NSAttributedString(), in: Self.column, hasArrow: true)
            #expect(shown.length == 0)
        }
    }
#endif
