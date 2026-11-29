import CoreModels
import DesignSystem
import Localization
import NetworkClient
import SwiftUI
import VLCKitSPM
#if os(iOS)
    import UIKit
#elseif os(macOS)
    import AppKit
#endif

// Full screen player for the video/audio containers and codecs AVFoundation can't decode
// (avi, webm, mkv, wmv, flv, mpg, mpeg; ogg, opus, wma), backed by libvlc via VLCKit: parity
// with the web client's player. `StreamingPreviewView` (AVPlayer) still handles the natively
// decodable formats.
//
// Streams from `GET /api/preview` (Range seekable) so large videos play without a full download.
// libvlc uses its own HTTP stack, not `URLSession`'s shared cookie storage, so the session cookie
// is passed explicitly as an `:http-cookie` option or the stream 401s. Archive entries pass a
// local file URL, which needs no cookie.

struct VLCPlayerView: View {
    let item: FileItem
    let url: URL
    let serverURL: URL
    let onDismiss: () -> Void
    private let onShare: (() -> Void)?
    private let onRename: (() -> Void)?
    private let onDownload: (() -> Void)?
    private let onDelete: (() -> Void)?
    /// Inside the gallery: the gallery draws the bars and owns rotation, so the player shows only
    /// the video and its playback controls.
    private let isEmbedded: Bool

    @StateObject private var controller = VLCPlaybackController()
    #if os(macOS)
        /// The preview router focuses itself first; the player takes focus after it so Space
        /// reaches it, while the arrow keys still bubble up to the router.
        @FocusState private var isKeyboardFocused: Bool
    #endif
    @State private var areControlsVisible = true
    /// libvlc runs its own HTTP stack, which can't present a TLS client certificate, so a server
    /// behind mTLS would just drop the stream. Say so up front instead of a generic failure.
    @State private var isBlockedByClientCertificate = false

    init(
        item: FileItem,
        url: URL,
        serverURL: URL,
        onDismiss: @escaping () -> Void,
        onShare: (() -> Void)? = nil,
        onRename: (() -> Void)? = nil,
        onDownload: (() -> Void)? = nil,
        onDelete: (() -> Void)? = nil,
        isEmbedded: Bool = false
    ) {
        self.item = item
        self.url = url
        self.serverURL = serverURL
        self.onDismiss = onDismiss
        self.onShare = onShare
        self.onRename = onRename
        self.onDownload = onDownload
        self.onDelete = onDelete
        self.isEmbedded = isEmbedded
    }

    private var chrome: some View {
        MediaPreviewChrome(
            item: item,
            serverURL: serverURL,
            isEmbedded: isEmbedded,
            onDismiss: onDismiss,
            onShare: onShare,
            onRename: onRename,
            onDownload: onDownload,
            onDelete: onDelete
        ) {
            playerStack
        }
    }

    private var playerStack: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VLCVideoSurface(player: controller.player)
                .ignoresSafeArea()

            // Transparent tap catcher above the libvlc drawable (which swallows touches of
            // its own) and below the controls, so taps in the empty area toggle the chrome
            // while the buttons/scrubber on top still get theirs first.
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { toggleControls() }
                .ignoresSafeArea()

            if controller.hasError || isBlockedByClientCertificate {
                VStack(spacing: .space12) {
                    IconKit.warning
                        .font(.system(size: .size44, weight: .regular))
                        .foregroundStyle(.white)
                    Text(isBlockedByClientCertificate
                        ? L10n.Media.clientCertificateUnsupported
                        : L10n.Archive.openFailed)
                        .type(.body2(.regular))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, .space24)
                    if isBlockedByClientCertificate, let onDownload {
                        DSButton(L10n.Common.download, icon: IconKit.download, style: .primary, action: onDownload)
                            .fixedSize()
                    }
                }
            } else {
                VLCPlaybackControls(controller: controller) { audioTile }
                    .opacity(areControlsVisible || hasAudioTile ? 1 : 0)
                    .allowsHitTesting(areControlsVisible || hasAudioTile)
                    .animation(
                        DSMotion.galleryFade,
                        value: areControlsVisible
                    )
            }
        }
    }

    private var hasAudioTile: Bool {
        #if os(macOS)
            item.isAudio
        #else
            false
        #endif
    }

    @ViewBuilder
    private var audioTile: some View {
        #if os(macOS)
            if hasAudioTile {
                MacFileTile(item: item, serverURL: serverURL, size: .size64)
            }
        #endif
    }

    var body: some View {
        chrome
            // Every play start shows the controls, and they stay until a tap hides them.
            .onChange(of: controller.isPlaying) { _, _ in
                areControlsVisible = true
            }
        #if os(macOS)
            // Space plays and pauses, as a Mac player does; the arrows keep stepping through the folder.
            .macKeyFocus($isKeyboardFocused)
            .task { isKeyboardFocused = true }
            .onKeyPress(.space) {
                controller.togglePlayPause()
                return .handled
            }
        #endif
            .onAppear {
                if item.isVideo, !isEmbedded {
                    OrientationLock.shared.unlock()
                }
                // Checked once here, not in init: SwiftUI rebuilds the struct on every parent update.
                isBlockedByClientCertificate = !url.isFileURL && ClientIdentityStore.shared.hasCertificate(for: url)
                guard !isBlockedByClientCertificate else { return }
                controller.start(url: url)
            }
            .onDisappear {
                if item.isVideo, !isEmbedded {
                    OrientationLock.shared.lock()
                }
                controller.stop()
            }
    }

    private func toggleControls() {
        areControlsVisible.toggle()
    }
}

#if os(iOS)
    /// libvlc rendering surface: hands the player a plain `UIView` as its `drawable`.
    private struct VLCVideoSurface: UIViewRepresentable {
        let player: VLCMediaPlayer

        func makeUIView(context _: Context) -> UIView {
            let view = UIView()
            view.backgroundColor = .black
            view.isUserInteractionEnabled = false
            player.drawable = view
            return view
        }

        func updateUIView(_: UIView, context _: Context) {}
    }
#else
    /// libvlc rendering surface: hands the player a layer backed `NSView` as its `drawable`.
    private struct VLCVideoSurface: NSViewRepresentable {
        let player: VLCMediaPlayer

        func makeNSView(context _: Context) -> NSView {
            let view = PassthroughView()
            view.wantsLayer = true
            view.layer?.backgroundColor = .black
            player.drawable = view
            return view
        }

        func updateNSView(_: NSView, context _: Context) {}

        /// Lets clicks fall through to the SwiftUI tap catcher above, like `isUserInteractionEnabled = false`.
        private final class PassthroughView: NSView {
            override func hitTest(_: NSPoint) -> NSView? {
                nil
            }
        }
    }
#endif
