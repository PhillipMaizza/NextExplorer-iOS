import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

struct PickedFilePicture<Fallback: View>: View {
    let file: PickedFile
    let size: CGFloat
    @ViewBuilder let fallback: (_ kind: String) -> Fallback

    var body: some View {
        let kind = (file.fileName as NSString).pathExtension.lowercased()
        if FileItem.isServerThumbnailKind(kind), kind != "svg" {
            LocalThumbnailView(url: file.fileURL, size: size, isVideo: FileItem.isVideoKind(kind))
        } else {
            fallback(kind)
                .frame(width: size, height: size)
        }
    }
}

#Preview("A document shows its icon") {
    PickedFilePicture(
        file: PickedFile(fileURL: URL(fileURLWithPath: "/tmp/notes.txt"), fileName: "notes.txt", size: 1),
        size: .size40
    ) { FileTypeIcon(kind: $0) }
        .padding(.space16)
}
