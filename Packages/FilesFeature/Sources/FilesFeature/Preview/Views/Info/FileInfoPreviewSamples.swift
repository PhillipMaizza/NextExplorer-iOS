import CoreModels
import Foundation
import NXTFoundation

struct FolderInfoSample {
    let name: String
    let usedBytes: Int64
    let fileCount: Int
    let dirCount: Int
    var isTruncated = false

    var item: FileItem {
        FileItem(name: name, path: "", dateModified: Date(), size: 0, kind: FileItem.directoryKind)
    }

    var metadata: FileMetadata {
        FileMetadata(
            path: name,
            name: name,
            kind: FileItem.directoryKind,
            size: Int64(ByteSize.kibibyte * 4),
            dateModified: Date(),
            dateCreated: Date().addingTimeInterval(-.day * 120),
            directory: FileMetadata.DirectorySummary(
                totalSize: usedBytes,
                fileCount: fileCount,
                dirCount: dirCount,
                isTruncated: isTruncated
            )
        )
    }

    var usage: StorageUsage {
        StorageUsage(path: name, size: usedBytes, free: Self.diskBytes - usedBytes, total: Self.diskBytes)
    }

    private static let diskBytes = Int64(100) * Int64(ByteSize.gibibyte)
}
