import FilesSupport
import Foundation

extension PickedFile {
    var kind: String {
        (fileName as NSString).pathExtension.lowercased()
    }

    var thumbnailKind: LocalThumbnailKind? {
        LocalThumbnailKind(fileName: fileName, size: size)
    }
}
