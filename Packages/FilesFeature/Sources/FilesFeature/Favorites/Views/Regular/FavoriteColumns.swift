import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

enum FavoriteColumn: Hashable {
    case name, location

    static let displayOrder: [Self] = [.name, .location]

    static func fit(width: CGFloat, sortedBy sorted: Self? = nil) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: BrowseTableMetrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
            byPriority: [(.location, BrowseTableMetrics.listLocationColumnMinWidth)],
            sortedBy: sorted
        )
    }

    var title: String {
        switch self {
        case .name: L10n.Sort.name
        case .location: L10n.FileInfo.rowLocation
        }
    }

    var comparator: KeyPathComparator<Favorite> {
        switch self {
        case .name: KeyPathComparator(\.displayName)
        case .location: KeyPathComparator(\.path)
        }
    }
}

struct FavoriteCell: View {
    let column: FavoriteColumn
    let favorite: Favorite
    let isOffline: Bool

    var body: some View {
        switch column {
        case .name:
            HStack(spacing: .space8) {
                FavoriteTile(favorite: favorite)
                Text(favorite.displayName).lineLimit(BrowseTableMetrics.nameLineLimit).truncationMode(.middle)
                if isOffline {
                    TableBadge(image: IconKit.downloadFill, label: L10n.Offline.badgeAvailable, tint: .tertiaryText)
                }
            }
        case .location:
            Text(InspectorLocation.trail(parent: (favorite.path as NSString).deletingLastPathComponent))
                .lineLimit(1)
                .truncationMode(.head)
                .foregroundStyle(.tableDetail)
        }
    }
}

#Preview("Cells") {
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(FavoritePreviewData.favorites) { favorite in
            HStack(spacing: .space16) {
                ForEach(FavoriteColumn.displayOrder, id: \.self) { column in
                    FavoriteCell(column: column, favorite: favorite, isOffline: favorite.id == "1")
                }
            }
        }
    }
    .padding()
}
