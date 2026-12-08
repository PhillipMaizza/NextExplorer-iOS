import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

enum OfflineColumnMetrics {
    static let locationColumnMinWidth: CGFloat = 200
}

enum OfflineTableRow: Identifiable, Equatable {
    case pinned(OfflinePinnedRootUsage)
    case saved(LocalDownload)

    var id: String {
        switch self {
        case let .pinned(usage): "pinned:\(usage.id)"
        case let .saved(download): "saved:\(download.id)"
        }
    }

    var pinned: OfflinePinnedRootUsage? {
        if case let .pinned(usage) = self {
            usage
        } else {
            nil
        }
    }

    var saved: LocalDownload? {
        if case let .saved(download) = self {
            download
        } else {
            nil
        }
    }

    var sortName: String {
        switch self {
        case let .pinned(usage): usage.displayName
        case let .saved(download): download.fileName
        }
    }

    var sortSize: Int64 {
        switch self {
        case let .pinned(usage): usage.sizeBytes
        case let .saved(download): download.size
        }
    }

    static func rows(pinned: [OfflinePinnedRootUsage], saved: [LocalDownload]) -> [Self] {
        pinned.map(Self.pinned) + saved.map(Self.saved)
    }
}

extension OfflineTableRow {
    var removeTitle: String {
        switch self {
        case .pinned: L10n.Common.remove
        case .saved: L10n.Common.delete
        }
    }

    var locationText: String {
        switch self {
        case let .pinned(usage): InspectorLocation.trail(parent: usage.parentPath)
        case .saved: L10n.Offline.sectionSavedEarlier
        }
    }
}

enum OfflineColumn: Hashable {
    case name, location, size

    static let displayOrder: [Self] = [.name, .location, .size]

    static func fit(width: CGFloat) -> TableColumnFit<Self> {
        TableColumnFit(
            width: width,
            nameWidth: BrowseTableMetrics.nameColumnMinWidth,
            spacing: RegularTableMetrics.columnSpacing,
            byPriority: [
                (.size, BrowseTableMetrics.sizeColumnWidth),
                (.location, OfflineColumnMetrics.locationColumnMinWidth),
            ]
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
    var matchedSource: PreviewMatchedSource?

    var body: some View {
        switch column {
        case .name:
            HStack(spacing: .space8) {
                icon
                FileNameText(name: row.sortName, isDirectory: row.pinned?.root.isDirectory == true)
                if row.pinned != nil {
                    TableFolderIcon(
                        image: MenuIcon.keepOffline.image,
                        tint: Color.accent,
                        size: BrowseTableMetrics.badgeSize
                    )
                    .accessibilityLabel(L10n.Offline.badgeAvailable)
                    if let title = OfflineSyncState(phase: phase).title {
                        Text(title).type(.body3(.regular)).foregroundStyle(.secondary)
                    }
                }
            }
        case .location:
            Text(row.locationText)
                .lineLimit(1)
                .truncationMode(.head)
                .foregroundStyle(.secondary)
        case .size:
            Text(FileSizeFormat.string(row.sortSize))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    private var icon: some View {
        Group {
            switch row {
            case let .pinned(usage) where usage.root.isDirectory:
                if let favorite = favorites.first(where: { $0.path == usage.root.path }) {
                    FavoriteTile(favorite: favorite)
                } else {
                    ItemTile(kind: usage.kind, isDirectory: true, size: BrowseTableMetrics.tileSize)
                }
            case let .pinned(usage):
                ItemTile(kind: usage.kind, isDirectory: false, size: BrowseTableMetrics.tileSize)
            case let .saved(download):
                ItemTile(name: download.fileName, isDirectory: false)
            }
        }
        .previewMatchedSource(matchedSource)
        .accessibilityHidden(true)
    }
}

enum OfflinePreviewData {
    static let pinned = [
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: SampleName.documents, isDirectory: true),
            sizeBytes: 45_000_000
        ),
        OfflinePinnedRootUsage(
            root: OfflinePinnedRoot(path: "Photos/trip.jpg", isDirectory: false),
            sizeBytes: 3_200_000
        ),
    ]

    static let saved = [
        LocalDownload(
            url: URL(fileURLWithPath: "/tmp/report.pdf"),
            fileName: SampleName.reportPDF,
            size: 1_200_000,
            modifiedDate: Date()
        ),
    ]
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
