import CoreModels
import DesignSystem
import FilesSupport
import SwiftUI

struct PickedFilePicture<Fallback: View>: View {
    let file: PickedFile
    let size: CGFloat
    @ViewBuilder let fallback: (_ kind: String) -> Fallback

    var body: some View {
        if let picture = file.thumbnailKind {
            LocalThumbnailView(url: file.fileURL, size: size, kind: picture) { fallback(file.kind) }
        } else {
            fallback(file.kind)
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
