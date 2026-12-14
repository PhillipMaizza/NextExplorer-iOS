import CoreModels
import FilesMediaPlayer
import FilesSupport
import NetworkClient
import SwiftUI

struct VLCPreviewView: View {
    let item: FileItem
    let url: URL
    let serverURL: URL
    let onDismiss: () -> Void
    var actions = PreviewItemActions()
    var isEmbedded = false

    var body: some View {
        VLCPlayerView(
            url: url,
            isVideo: item.isVideo,
            isAudio: item.isAudio,
            cookies: { HTTPCookieStorage.appSession.cookies(for: $0) ?? [] },
            isStreamBlocked: VLCStreamAccess.isBlockedByClientCertificate,
            onDownload: actions.download,
            isEmbedded: isEmbedded
        ) {
            #if os(macOS)
                FileTile(item: item, serverURL: serverURL, size: .size64)
            #endif
        } chrome: { player in
            MediaPreviewChrome(
                item: item,
                serverURL: serverURL,
                isEmbedded: isEmbedded,
                onDismiss: onDismiss,
                actions: actions
            ) {
                player
            }
        }
    }
}

#Preview {
    VLCPreviewView(
        item: FileItem(name: "clip.webm", path: "", dateModified: .distantPast, size: 3_667_214, kind: "webm"),
        url: URL(fileURLWithPath: "/"),
        serverURL: URL(fileURLWithPath: "/"),
        onDismiss: {}
    )
}
