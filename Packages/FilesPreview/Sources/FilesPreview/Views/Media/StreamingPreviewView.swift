import CoreModels
import DesignSystem
import FilesMediaPlayer
import FilesSupport
import SampleData
import SwiftUI

struct StreamingPreviewView: View {
    private let item: FileItem
    private let serverURL: URL
    private let onDismiss: () -> Void
    private let onPlaybackFailed: (() -> Void)?
    private let actions: PreviewItemActions
    private let isEmbedded: Bool

    @State private var playback: StreamingPlayback

    init(
        item: FileItem,
        url: URL,
        serverURL: URL,
        onDismiss: @escaping () -> Void,
        onPlaybackFailed: (() -> Void)? = nil,
        actions: PreviewItemActions = PreviewItemActions(),
        isEmbedded: Bool = false
    ) {
        self.item = item
        self.serverURL = serverURL
        self.onDismiss = onDismiss
        self.onPlaybackFailed = onPlaybackFailed
        self.actions = actions
        self.isEmbedded = isEmbedded
        // Only describes what to play: the player itself is built once, by the view SwiftUI keeps.
        _playback = State(initialValue: StreamingPlayback(
            url: url,
            fileExtension: (item.name as NSString).pathExtension
        ))
    }

    var body: some View {
        StreamingPlayerView(
            player: playback.player,
            isVideo: item.isVideo,
            onPlaybackFailed: onPlaybackFailed,
            onTearDown: { playback.tearDown() },
            isEmbedded: isEmbedded
        ) {
            if item.isVideo, item.supportsThumbnail {
                ThumbnailImage(
                    serverURL: serverURL,
                    path: item.id,
                    signature: item.cacheSignature,
                    fallbackIcon: IconKit.document,
                    iconTint: Color.secondaryDS
                )
                .scaledToFit()
                .background(Color.black)
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }
        } chrome: { player, speed in
            MediaPreviewChrome(
                item: item,
                serverURL: serverURL,
                isEmbedded: isEmbedded,
                playbackSpeed: speed,
                onDismiss: onDismiss,
                actions: actions
            ) {
                player
            }
        }
    }
}

#Preview("Video") {
    StreamingPreviewView(
        item: FileItem(name: SampleName.clipMP4, path: "", dateModified: .distantPast, size: 0, kind: "mp4"),
        url: URL(fileURLWithPath: "/"),
        serverURL: SampleServer.url,
        onDismiss: {}
    )
}
