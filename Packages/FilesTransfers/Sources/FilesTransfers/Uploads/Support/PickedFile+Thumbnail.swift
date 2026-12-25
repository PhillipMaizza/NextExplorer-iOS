import CoreModels
import FilesSupport
import Foundation

extension PickedFile {
    var kind: String {
        (fileName as NSString).pathExtension.lowercased()
    }

    var thumbnailKind: LocalThumbnailKind? {
        if FileItem.isVideoKind(kind) {
            return .video
        }
        if FileItem.isServerThumbnailKind(kind), kind != "svg" {
            return .image
        }
        let item = FileItem(name: fileName, path: "", dateModified: .distantPast, size: size, kind: kind)
        return DocumentThumbnailStore.isEligible(item) ? .document : nil
    }
}
