import DesignSystem
import FilesSupport
import Foundation
import Localization
import SwiftUI

enum SharedTableMetrics {
    #if os(macOS)
        static let nameColumnMinWidth = BrowseTableMetrics.nameColumnMinWidth
        static let dateColumnWidth: CGFloat = 120
        static let audienceColumnWidth: CGFloat = .size96
        static let downloadsColumnWidth: CGFloat = .size96
        static let columnSpacing = DSTableMetrics.columnSpacing
    #else
        static let nameColumnMinWidth: CGFloat = 240
        static let dateColumnWidth: CGFloat = 150
        static let audienceColumnWidth: CGFloat = .size112
        static let downloadsColumnWidth: CGFloat = .size112
        static let columnSpacing = RegularTableMetrics.columnSpacing
    #endif
    static let sharerColumnWidth: CGFloat = 180
}

struct SharedTableColumns: Equatable {
    enum Column: Hashable {
        case name
        case audience
        case sharer
        case expires
        case lastOpened
        case downloads
        case received

        static let displayOrder: [Self] = [.name, .audience, .sharer, .expires, .lastOpened, .downloads, .received]

        var title: String {
            switch self {
            case .name: L10n.Sort.name
            case .audience: L10n.Shared.metaSharedWith
            case .sharer: L10n.Shared.metaSharedBy
            case .expires: L10n.Shared.metaExpires
            case .lastOpened: L10n.Shared.metaLastOpened
            case .downloads: L10n.Shared.metaDownloads
            case .received: L10n.Shared.metaReceived
            }
        }

        func comparator(_ order: SortOrder) -> KeyPathComparator<SharedTableRow> {
            switch self {
            case .name: KeyPathComparator(\.name, order: order)
            case .audience: KeyPathComparator(\.recipientCount, order: order)
            case .sharer: KeyPathComparator(\.sharer, order: order)
            case .expires: KeyPathComparator(\.expirySortDate, order: order)
            case .lastOpened: KeyPathComparator(\.lastOpenedSortDate, order: order)
            case .downloads: KeyPathComparator(\.downloadCount, order: order)
            case .received: KeyPathComparator(\.createdAt, order: order)
            }
        }

        static func sorted(by sortOrder: [KeyPathComparator<SharedTableRow>]) -> Self? {
            let keyPath = sortOrder.first?.keyPath
            return displayOrder.first { $0.comparator(.forward).keyPath == keyPath }
        }

        static func defaultSortOrder(isByMe: Bool) -> [KeyPathComparator<SharedTableRow>] {
            [isByMe ? name.comparator(.forward) : received.comparator(.reverse)]
        }
    }

    private typealias Metrics = SharedTableMetrics

    private let fit: TableColumnFit<Column>

    init(width: CGFloat, isByMe: Bool, sortedBy sorted: Column? = nil) {
        let byPriority: [(Column, CGFloat)] = isByMe
            ? [
                (.expires, Metrics.dateColumnWidth),
                (.audience, Metrics.audienceColumnWidth),
            ] + Self.byMeTail
            : [
                (.sharer, Metrics.sharerColumnWidth),
                (.expires, Metrics.dateColumnWidth),
                (.received, Metrics.dateColumnWidth),
            ]
        fit = TableColumnFit(
            width: width,
            nameWidth: Metrics.nameColumnMinWidth,
            spacing: Metrics.columnSpacing,
            byPriority: byPriority,
            sortedBy: sorted
        )
    }

    #if os(macOS)
        private static let byMeTail: [(Column, CGFloat)] = [
            (.lastOpened, Metrics.dateColumnWidth),
            (.downloads, Metrics.downloadsColumnWidth),
        ]
    #else
        private static let byMeTail: [(Column, CGFloat)] = [
            (.downloads, Metrics.downloadsColumnWidth),
            (.lastOpened, Metrics.dateColumnWidth),
        ]
    #endif

    func shows(_ column: Column) -> Bool {
        fit.shows(column)
    }

    var visible: [Column] {
        Column.displayOrder.filter { $0 == .name || shows($0) }
    }
}
