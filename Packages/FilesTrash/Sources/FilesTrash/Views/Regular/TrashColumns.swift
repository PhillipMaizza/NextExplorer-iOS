import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum TrashColumnMetrics {
    static let subtitleSkeletonLength = 44
    #if os(macOS)
        static let nameColumnMinWidth: CGFloat = 160
        static let locationColumnMinWidth: CGFloat = 110
    #else
        static let nameColumnMinWidth: CGFloat = 200
        static let locationColumnMinWidth: CGFloat = 140
    #endif
    static let removedColumnWidth: CGFloat = 104
    static let deletedByColumnWidth: CGFloat = 132
    static let dateColumnWidth: CGFloat = 116
    static let sizeColumnWidth: CGFloat = 70
    /// An item whose volume is gone reads as out of reach.
    static let unavailableOpacity: Double = .opacityHalf
}

extension TrashSortOption {
    private typealias Metrics = TrashColumnMetrics

    static func fit(width: CGFloat, sortedBy sorted: Self? = nil) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: Metrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
            byPriority: byPriority,
            sortedBy: sorted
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
            (.removed, Metrics.removedColumnWidth),
            (.location, Metrics.locationColumnMinWidth),
            (.size, Metrics.sizeColumnWidth),
            (.deletedOn, Metrics.dateColumnWidth),
            (.deletedBy, Metrics.deletedByColumnWidth),
        ]
    #endif

    var tableTitle: String {
        switch self {
        case .removed: L10n.Trash.columnDaysLeft
        case .name, .size, .deletedOn, .location, .deletedBy: title
        }
    }

    static let displayOrder: [Self] = [.name, .location, .deletedBy, .deletedOn, .removed, .size]
}

struct TrashCell: View {
    let column: TrashSortOption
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
                    TableBadge(image: MenuIcon.shareLink.image, label: L10n.Trash.sharesBadge, tint: .secondaryDS)
                }
            }
            .opacity(item.isAvailable ? 1 : TrashColumnMetrics.unavailableOpacity)
        case .location:
            Text(item.isAvailable ? PathTrail.text(item.sortLocation) : item.sortLocation)
                .lineLimit(1)
                .truncationMode(.middle)
                .foregroundStyle(.tableDetail)
        case .deletedBy:
            Text(TrashRowText.deletedBy(item)).foregroundStyle(.tableDetail)
        case .deletedOn:
            Text(TrashRowText.deletedOn(item) ?? "").foregroundStyle(.tableDetail)
        case .removed:
            Text(TrashRowText.daysLeft(item, now: now, calendar: calendar) ?? "")
                .foregroundStyle(.tableDetail)
                .monospacedDigit()
                .accessibilityLabel(TrashRowText.removal(item, now: now, calendar: calendar) ?? "")
        case .size:
            Text(TrashRowText.sizeText(isDirectory: item.isDirectory, size: item.size))
                .foregroundStyle(.tableDetail)
                .monospacedDigit()
        }
    }
}

#Preview("Cells") {
    let store = TrashPreviewData.trash()
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(store.displayedItems) { item in
            HStack(spacing: .space16) {
                ForEach(TrashSortOption.displayOrder, id: \.self) { column in
                    TrashCell(column: column, item: item, now: store.now, calendar: store.calendar)
                }
            }
        }
    }
    .padding()
}
