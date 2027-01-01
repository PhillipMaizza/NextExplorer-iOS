import CoreModels
import FilesMediaPlayer
import SwiftUI

struct MediaPreviewChrome<Content: View>: View {
    let item: FileItem
    let serverURL: URL
    let isEmbedded: Bool
    var hasOpenWithPage = false
    var playbackSpeed: Binding<PlaybackSpeed>?
    let onDismiss: () -> Void
    var actions = PreviewItemActions()
    @ViewBuilder let content: Content

    var body: some View {
        if isEmbedded {
            content
        } else {
            NavigationStack {
                content
                    .previewChrome(
                        title: item.name,
                        systemShare: .remote(item, serverURL: serverURL),
                        onShareLink: actions.share,
                        onRename: actions.rename,
                        onDownload: actions.download,
                        onDelete: actions.delete,
                        file: item,
                        hasOpenWithPage: hasOpenWithPage,
                        playbackSpeed: playbackSpeed,
                        onClose: onDismiss
                    )
            }
            #if os(iOS)
            .preferredColorScheme(.dark)
            #endif
        }
    }
}

#Preview {
    MediaPreviewChrome(
        item: FileItem(name: "clip.webm", path: "", dateModified: .distantPast, size: 3_667_214, kind: "webm"),
        serverURL: URL(fileURLWithPath: "/"),
        isEmbedded: false,
        onDismiss: {}
    ) {
        Color.black
    }
}
