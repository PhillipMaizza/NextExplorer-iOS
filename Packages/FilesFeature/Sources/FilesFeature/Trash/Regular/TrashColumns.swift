import CoreModels
import DesignSystem
import Localization
import SwiftUI

enum TrashColumnMetrics {
    #if os(macOS)
        static let nameColumnMinWidth: CGFloat = 160
        static let removedColumnWidth: CGFloat = 130
        static let locationColumnMinWidth: CGFloat = 110
        static let columnSpacing = DSTableMetrics.columnSpacing
    #else
        static let nameColumnMinWidth: CGFloat = 240
        static let removedColumnWidth: CGFloat = 190
        static let locationColumnMinWidth: CGFloat = 160
        static let columnSpacing = RegularTableMetrics.columnSpacing
    #endif
    static let deletedByColumnWidth: CGFloat = 100
    static let dateColumnWidth: CGFloat = 116
    static let sizeColumnWidth: CGFloat = 70
    static let unavailableOpacity: Double = .opacityHalf
}

enum TrashColumn: Hashable {
    case name, location, deletedBy, deletedOn, removed, size

    private typealias Metrics = TrashColumnMetrics

    static func fit(width: CGFloat) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: Metrics.nameColumnMinWidth,
            spacing: Metrics.columnSpacing,
            byPriority: byPriority
        )
    }

    #if os(macOS)
        private static let byPriority: [(Self, CGFloat)] = [
            (.deletedOn, Metrics.dateColumnWidth),
            (.location, Metrics.locationColumnMinWidth),
            (.removed, Metrics.removedColumnWidth),
            (.size, Metrics.sizeColumnWidth),
            (.deletedBy, Metrics.deletedByColumnWidth),
        ]
    #else
        private static let byPriority: [(Self, CGFloat)] = [
            (.location, Metrics.locationColumnMinWidth),
            (.removed, Metrics.removedColumnWidth),
            (.size, Metrics.sizeColumnWidth),
            (.deletedOn, Metrics.dateColumnWidth),
            (.deletedBy, Metrics.deletedByColumnWidth),
        ]
    #endif

    static let displayOrder: [Self] = [.name, .location, .deletedBy, .deletedOn, .removed, .size]

    var title: String {
        switch self {
        case .name: L10n.Sort.name
        case .location: L10n.Trash.columnOriginalLocation
        case .deletedBy: L10n.Trash.columnDeletedBy
        case .deletedOn: L10n.Trash.columnDeletedOn
        case .removed: L10n.Trash.columnRemoved
        case .size: L10n.Sort.size
        }
    }

    var sortOption: TrashSortOption {
        switch self {
        case .name: .name
        case .deletedOn: .deletedOn
        case .size: .size
        case .location: .location
        case .deletedBy: .deletedBy
        case .removed: .removed
        }
    }

    init(_ option: TrashSortOption) {
        switch option {
        case .name: self = .name
        case .deletedOn: self = .deletedOn
        case .size: self = .size
        case .location: self = .location
        case .deletedBy: self = .deletedBy
        case .removed: self = .removed
        }
    }
}

struct TrashCell: View {
    let column: TrashColumn
    let item: TrashItem
    let now: Date
    let calendar: Calendar

    var body: some View {
        switch column {
        case .name:
            HStack(spacing: .space8) {
                ItemTile(name: item.name, isDirectory: item.isDirectory)
                FileNameText(name: item.name, isDirectory: item.isDirectory)
                if item.shareCount > 0 {
                    TableBadge(image: MenuIcon.shareLink.image, label: L10n.Trash.sharesBadge)
                }
            }
            .opacity(item.isAvailable ? 1 : TrashColumnMetrics.unavailableOpacity)
        case .location:
            Text(item.isAvailable ? PathTrail.text(item.sortLocation) : item.sortLocation)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.secondary)
        case .deletedBy:
            Text(TrashRowText.deletedBy(item)).foregroundStyle(.secondary)
        case .deletedOn:
            Text(TrashRowText.deletedOn(item) ?? "").foregroundStyle(.secondary)
        case .removed:
            Text(TrashRowText.removal(item, now: now, calendar: calendar) ?? "")
                .foregroundStyle(.secondary)
        case .size:
            Text(item.isDirectory ? L10n.Browse.noValue : item.size.map(FileSizeFormat.string) ?? "")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }
}

#Preview("Cells") {
    let store = TrashPreviewData.trash()
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(store.displayedItems) { item in
            HStack(spacing: .space16) {
                ForEach(TrashColumn.displayOrder, id: \.self) { column in
                    TrashCell(column: column, item: item, now: .now, calendar: .current)
                }
            }
        }
    }
    .padding()
}
