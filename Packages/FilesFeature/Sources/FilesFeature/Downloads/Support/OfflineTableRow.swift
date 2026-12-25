import CoreModels
import FilesClient
import FilesSettings
import Foundation

public enum OfflineTableRow: Identifiable, Equatable, Sendable {
    case pinned(OfflinePinnedRootUsage)
    case saved(LocalDownload)

    public var id: String {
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

    var size: Int64? {
        switch self {
        case let .pinned(usage): usage.sizeBytes
        case let .saved(download): download.size
        }
    }

    var sortSize: Int64 {
        size ?? 0
    }

    static func rows(pinned: [OfflinePinnedRootUsage], saved: [LocalDownload]) -> [Self] {
        pinned.map(Self.pinned) + saved.map(Self.saved)
    }
}

extension OfflineTableRow {
    var inspectorItem: FileItem {
        switch self {
        case let .pinned(usage):
            let path = usage.root.path as NSString
            return FileItem(
                name: usage.displayName,
                path: usage.parentPath,
                dateModified: usage.copy?.dateModified ?? FileItem.unknownDate,
                size: usage.sizeBytes ?? 0,
                kind: usage.root.isDirectory ? FileItem.directoryKind : path.pathExtension.lowercased()
            )
        case let .saved(download):
            return FileItem(
                name: download.fileName,
                path: "",
                dateModified: download.modifiedDate,
                size: download.size,
                kind: (download.fileName as NSString).pathExtension.lowercased()
            )
        }
    }
}
