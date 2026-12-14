import AppStorageKeys
import ComposableArchitecture
import CoreModels
import FilesClient
import SampleData
import SwiftUI

/// Plays a video or audio file from the right source: a complete pinned copy when "prefer offline
/// copies" is on, otherwise the Range seekable preview stream, with an unverified pinned copy kept
/// as the fallback for when the stream fails offline. Shared by the full screen player and the
/// gallery's media page.
public struct MediaPreview: View {
    let item: FileItem
    let serverURL: URL
    var isEmbedded = false
    var onDismiss: () -> Void = {}
    var actions = PreviewItemActions()

    /// When on, a fully downloaded copy plays locally even online; off streams when online and uses
    /// the local copy only as an offline fallback.
    @AppStorage(AppStorageKeys.preferOfflineMedia) private var shouldPreferOfflineMedia = true

    @State private var store = Store(initialState: MediaSourcesFeature.State()) { MediaSourcesFeature() }

    public init(
        item: FileItem,
        serverURL: URL,
        isEmbedded: Bool = false,
        onDismiss: @escaping () -> Void = {},
        actions: PreviewItemActions = PreviewItemActions()
    ) {
        self.item = item
        self.serverURL = serverURL
        self.isEmbedded = isEmbedded
        self.onDismiss = onDismiss
        self.actions = actions
    }

    private var sourcesID: String {
        "\(item.id)\u{0}\(item.cacheSignature)\u{0}\(shouldPreferOfflineMedia)"
    }

    public var body: some View {
        // Never empty: SwiftUI runs no task on a view that has nothing in it, so without the black
        // behind it the sources below were never looked up, the player never started and a gallery
        // page holding it had no size at all.
        ZStack {
            Color.black
            if let sources = store.sources, let url = sources.playback {
                player(url: url, offlineFallbackURL: sources.offlineFallback)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityIdentifiers.Media.player)
        .task(id: sourcesID) {
            await store.send(.lookupRequested(.init(
                item: item, serverURL: serverURL, shouldPreferOffline: shouldPreferOfflineMedia
            ))).finish()
        }
    }

    private func player(url: URL, offlineFallbackURL: URL?) -> some View {
        // Native formats start on AVPlayer and fall back to libvlc on a decode failure; the rest
        // start on libvlc directly.
        VideoPlayerHost(
            item: item,
            url: url,
            serverURL: serverURL,
            shouldPreferNative: item.isNativelyPlayable,
            offlineFallbackURL: offlineFallbackURL,
            onDismiss: onDismiss,
            actions: actions,
            isEmbedded: isEmbedded
        )
    }
}

#Preview("Video") {
    MediaPreview(
        item: FileItem(
            name: SampleName.clipMP4,
            path: "Videos",
            dateModified: .distantPast,
            size: 1_048_576,
            kind: "mp4"
        ),
        serverURL: SampleServer.url
    )
}

#Preview("Embedded audio") {
    MediaPreview(
        item: FileItem(name: "song.mp3", path: "Music", dateModified: .distantPast, size: 4_194_304, kind: "mp3"),
        serverURL: SampleServer.url,
        isEmbedded: true
    )
}
