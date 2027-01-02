import DesignSystem
@testable import FilesShared
import FilesShareLinks
@testable import FilesSupport
import Localization
import SwiftUI
import Testing
import TestUtils

@MainActor
struct SharedTextFitTests {
    private nonisolated static let columns: [(SharedTableColumns.Column, CGFloat)] = [
        (.audience, SharedTableMetrics.audienceColumnWidth),
        (.expires, SharedTableMetrics.dateColumnWidth),
        (.lastOpened, SharedTableMetrics.dateColumnWidth),
        (.downloads, SharedTableMetrics.downloadsColumnWidth),
    ]

    @Test("Column titles fit in every language", arguments: LocalizationOverride.supportedLanguages, columns)
    func columnTitlesFit(language: String, column: (SharedTableColumns.Column, CGFloat)) {
        let title = LocalizationOverride.withLanguage(language) { column.0.title }
        let size = TextFit.size(of: Text(title).type(.body2(.regular)).lineLimit(1))
        #expect(size.width * RegularTableMetrics.textMinimumScale <= column.1, "\(title)")
    }

    #if os(macOS)
        @Test(
            "A sorted column of the Mac table shows its whole title in every language",
            arguments: LocalizationOverride.supportedLanguages,
            columns
        )
        func sortedMacTitlesFit(language: String, column: (SharedTableColumns.Column, CGFloat)) {
            let title = LocalizationOverride.withLanguage(language) { column.0.title }
            let header = NSTableHeaderCell(textCell: title).attributedStringValue
            let frame = NSRect(x: 0, y: 0, width: column.1, height: 28)
            let shown = MacTableFlatHeader.fitted(header, in: frame, hasArrow: true)
            let room = MacTableFlatHeader.titleFrame(for: shown.size(), in: frame, hasArrow: true, isMirrored: false)
            #expect(shown.size().width <= room.width, "\(title)")
        }
    #endif

    @Test("The days left fit in every language", arguments: LocalizationOverride.supportedLanguages)
    func daysLeftFit(language: String) {
        let text = LocalizationOverride.withLanguage(language) { ShareExpiryNotice.daysLeft(7).cellText }
        let size = TextFit.size(of: Text(text).type(.body2(.semibold)).lineLimit(1))
        #expect(size.width * RegularTableMetrics.textMinimumScale <= SharedTableMetrics.dateColumnWidth, "\(text)")
    }

    @Test(
        "The Anyone filter shows its whole name, unbroken, in every language",
        arguments: LocalizationOverride.supportedLanguages
    )
    func anyoneFits(language: String) {
        let title = LocalizationOverride.withLanguage(language) { L10n.Shared.filterAnyone }
        let label = Text(title).type(.caption(.regular)).multilineTextAlignment(.center)
        let width = SharedPeopleRail.compactItemWidth
        let shown = TextFit.size(of: label.lineLimit(SharedPeopleRail.labelLines(for: title)), width: width)
        let words = title.split(separator: " ").map { TextFit.size(of: Text($0).type(.caption(.regular))) }

        #expect(words.allSatisfy { $0.width * RegularTableMetrics.textMinimumScale <= width }, "\(title) is cut")
        #expect(words.count > 1 || shown.height == words.first?.height, "\(title) wraps inside the word")
        #expect(words.count == 1 || shown.height == TextFit.size(of: label, width: width).height, "\(title) is cut")
    }
}
