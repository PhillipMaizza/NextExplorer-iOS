import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

extension OfflineTableRow {
    var removeTitle: String {
        L10n.Browse.actionRemoveFromOffline
    }

    var locationText: String {
        switch self {
        case let .pinned(usage): InspectorLocation.trail(parent: usage.parentPath)
        case .saved: Self.onThisDevice
        }
    }

    var locationIcon: Image? {
        pinned == nil ? nil : IconKit.folderFill
    }

    private static var onThisDevice: String {
        #if os(macOS)
            L10n.Offline.thisMacOnly
        #else
            L10n.Offline.thisIPadOnly
        #endif
    }
}

enum OfflineColumn: Hashable {
    case name, location, size

    static let displayOrder: [Self] = [.name, .location, .size]

    static func fit(width: CGFloat, sortedBy sorted: Self? = nil) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: BrowseTableMetrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
            byPriority: [
                (.size, BrowseTableMetrics.sizeColumnWidth),
                (.location, BrowseTableMetrics.listLocationColumnMinWidth),
            ],
            sortedBy: sorted
        )
    }

    var title: String {
        switch self {
        case .name: L10n.Sort.name
        case .location: L10n.FileInfo.rowLocation
        case .size: L10n.Sort.size
        }
    }

    var sortOption: OfflineTabFeature.SortOption? {
        switch self {
        case .name: .name
        case .size: .size
        case .location: nil
        }
    }

    init?(_ option: OfflineTabFeature.SortOption) {
        switch option {
        case .name: self = .name
        case .size: self = .size
        case .dateAdded: return nil
        }
    }
}

struct OfflineCell: View {
    let column: OfflineColumn
    let row: OfflineTableRow
    let phase: OfflineDownloadProgress.Phase
    let favorites: IdentifiedArrayOf<Favorite>
    var serverURL: URL?
    var matchedSource: PreviewMatchedSource?

    var body: some View {
        switch column {
        case .name:
            HStack(spacing: .space8) {
                icon
                VStack(alignment: .leading, spacing: .space2) {
                    HStack(spacing: .space8) {
                        FileNameText(name: row.sortName, isDirectory: row.pinned?.root.isDirectory == true)
                        if row.pinned != nil {
                            TableBadge(
                                image: IconKit.downloadFill,
                                label: L10n.Offline.badgeAvailable,
                                tint: .tertiaryText
                            )
                        }
                    }
                    if row.pinned != nil, let title = OfflineSyncState(phase: phase).problemTitle {
                        Text(title).type(.caption(.regular)).foregroundStyle(.tableDetail)
                    }
                }
            }
        case .location:
            Text(row.locationText)
                .lineLimit(1)
                .truncationMode(.head)
                .foregroundStyle(.tableDetail)
        case .size:
            Text(row.size.map(FileSizeFormat.string) ?? "")
                .foregroundStyle(.tableDetail)
                .monospacedDigit()
        }
    }

    private var icon: some View {
        Group {
            switch row {
            case let .pinned(usage):
                if let file = usage.thumbnailFile {
                    FileTile(item: file, serverURL: serverURL)
                } else if let favorite = favorites.first(where: { $0.path == usage.root.path }) {
                    FavoriteTile(favorite: favorite)
                } else {
                    ItemTile(kind: usage.kind, isDirectory: true, size: BrowseTableMetrics.tileSize)
                }
            case let .saved(download):
                let fallback = ItemTile(name: download.fileName, isDirectory: false)
                if let kind = LocalThumbnailKind(fileName: download.fileName, size: download.size) {
                    LocalThumbnailView(url: download.url, size: BrowseTableMetrics.tileSize, kind: kind) { fallback }
                } else {
                    fallback
                }
            }
        }
        .previewMatchedSource(matchedSource)
        .accessibilityHidden(true)
    }
}

#Preview("Cells") {
    VStack(alignment: .leading, spacing: .space12) {
        ForEach(OfflineTableRow.rows(pinned: OfflinePreviewData.pinned, saved: OfflinePreviewData.saved)) { row in
            HStack(spacing: .space16) {
                ForEach(OfflineColumn.displayOrder, id: \.self) { column in
                    OfflineCell(column: column, row: row, phase: .idle, favorites: [])
                }
            }
        }
    }
    .padding()
}
