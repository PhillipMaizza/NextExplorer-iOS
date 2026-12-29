import CoreModels
import Foundation

public extension LocalThumbnailKind {
    init?(fileName: String, size: Int64) {
        let kind = (fileName as NSString).pathExtension.lowercased()
        if FileItem.isVideoKind(kind) {
            self = .video
            return
        }
        if FileItem.isServerThumbnailKind(kind), kind != "svg" {
            self = .image
            return
        }
        let item = FileItem(name: fileName, path: "", dateModified: .distantPast, size: size, kind: kind)
        guard DocumentThumbnailStore.isEligible(item) else { return nil }
        self = .document
    }
}
