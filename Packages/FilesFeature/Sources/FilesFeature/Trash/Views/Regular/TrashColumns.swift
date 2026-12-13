import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum TrashColumnMetrics {
    #if os(macOS)
        static let nameColumnMinWidth: CGFloat = 160
        static let removedColumnWidth: CGFloat = 130
        static let locationColumnMinWidth: CGFloat = 110
    #else
        static let nameColumnMinWidth: CGFloat = 240
        static let removedColumnWidth: CGFloat = 190
        static let locationColumnMinWidth: CGFloat = 160
    #endif
    static let deletedByColumnWidth: CGFloat = 100
    static let dateColumnWidth: CGFloat = 116
    static let sizeColumnWidth: CGFloat = 70
    /// An item whose volume is gone reads as out of reach.
    static let unavailableOpacity: Double = .opacityHalf
}

extension TrashSortOption {
    private typealias Metrics = TrashColumnMetrics

    static func fit(width: CGFloat) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: Metrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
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
                .foregroundStyle(.secondary)
        case .deletedBy:
            Text(TrashRowText.deletedBy(item)).foregroundStyle(.secondary)
        case .deletedOn:
            Text(TrashRowText.deletedOn(item) ?? "").foregroundStyle(.secondary)
        case .removed:
            Text(TrashRowText.removal(item, now: now, calendar: calendar) ?? "")
                .foregroundStyle(.secondary)
        case .size:
            Text(TrashRowText.sizeText(isDirectory: item.isDirectory, size: item.size))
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
                ForEach(TrashSortOption.displayOrder, id: \.self) { column in
                    TrashCell(column: column, item: item, now: store.now, calendar: store.calendar)
                }
            }
        }
    }
    .padding()
}
