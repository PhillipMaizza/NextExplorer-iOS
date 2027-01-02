import DesignSystem
@testable import FilesSupport
import Foundation
import Localization
import NXTFoundation
import SwiftUI
import Testing
import TestUtils

@MainActor
struct TableTextFitTests {
    private static let portraitSidebarLabelWidth: CGFloat = 170

    private nonisolated static let columns: [(BrowseColumn, CGFloat)] = [
        (.date, BrowseTableMetrics.dateColumnWidth),
        (.size, BrowseTableMetrics.sizeColumnWidth),
        (.kind, BrowseTableMetrics.kindColumnWidth),
    ]

    private func narrowest(_ text: String, trait: Typography.TextType) -> CGFloat {
        TextFit.size(of: Text(text).type(trait).lineLimit(1)).width * RegularTableMetrics.textMinimumScale
    }

    @Test("Column titles fit in every language", arguments: LocalizationOverride.supportedLanguages, columns)
    func columnTitlesFit(language: String, column: (BrowseColumn, CGFloat)) {
        let title = LocalizationOverride.withLanguage(language) { column.0.title }
        #expect(narrowest(title, trait: .body2(.regular)) <= column.1, "\(title)")
    }

    @Test("A date in December fits in every language", arguments: LocalizationOverride.supportedLanguages)
    func datesFit(language: String) {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: language)
        let date = formatter.string(from: MockDate.date.addingTimeInterval(44 * .day))
        #expect(narrowest(date, trait: .body2(.regular)) <= BrowseTableMetrics.dateColumnWidth, "\(date)")
    }

    @Test(
        "The sidebar's last rows fit in every language",
        arguments: LocalizationOverride.supportedLanguages,
        FooterRow.allCases
    )
    func sidebarLabelsFit(language: String, row: FooterRow) {
        let title = LocalizationOverride.withLanguage(language) { row.title }
        #expect(narrowest(title, trait: .body1(.regular)) <= Self.portraitSidebarLabelWidth, "\(title)")
    }

    enum FooterRow: CaseIterable {
        case support, help

        var title: String {
            switch self {
            case .support: L10n.TipJar.title
            case .help: L10n.Settings.rowSupport
            }
        }
    }
}
