import DesignSystem
import Localization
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

public struct VLCPlayerView<Artwork: View, Chrome: View>: View {
    private let url: URL
    private let isVideo: Bool
    private let isAudio: Bool
    private let cookies: (URL) -> [HTTPCookie]
    private let isStreamBlocked: (URL) -> Bool
    private let onDownload: (() -> Void)?
    /// Inside the gallery: the gallery draws the bars and owns rotation, so the player shows only
    /// the video and its playback controls.
    private let isEmbedded: Bool
    private let artwork: Artwork
    private let chrome: (AnyView) -> Chrome

    @State private var controller = VLCPlaybackController()
    #if os(macOS)
        /// The preview router focuses itself first; the player takes focus after it so Space
        /// reaches it, while the arrow keys still bubble up to the router.
        @FocusState private var isKeyboardFocused: Bool
    #endif
    @State private var stage = PlayerChromeStage.controlsShown

    public init(
        url: URL,
        isVideo: Bool,
        isAudio: Bool,
        cookies: @escaping (URL) -> [HTTPCookie],
        isStreamBlocked: @escaping (URL) -> Bool,
        onDownload: (() -> Void)? = nil,
        isEmbedded: Bool = false,
        @ViewBuilder artwork: () -> Artwork,
        @ViewBuilder chrome: @escaping (AnyView) -> Chrome
    ) {
        self.url = url
        self.isVideo = isVideo
        self.isAudio = isAudio
        self.cookies = cookies
        self.isStreamBlocked = isStreamBlocked
        self.onDownload = onDownload
        self.isEmbedded = isEmbedded
        self.artwork = artwork()
        self.chrome = chrome
    }

    init(
        stage: PlayerChromeStage,
        url: URL,
        isVideo: Bool,
        isAudio: Bool,
        @ViewBuilder artwork: () -> Artwork,
        @ViewBuilder chrome: @escaping (AnyView) -> Chrome
    ) {
        self.init(
            url: url,
            isVideo: isVideo,
            isAudio: isAudio,
            cookies: { _ in [] },
            isStreamBlocked: { _ in false },
            artwork: artwork,
            chrome: chrome
        )
        _stage = State(initialValue: stage)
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

            if controller.status == .failed || stage.isBlockedByClientCertificate {
                failure
            } else {
                VLCPlaybackControls(controller: controller) { audioTile }
                    .opacity(stage.areControlsVisible || hasAudioTile ? 1 : 0)
                    .allowsHitTesting(stage.areControlsVisible || hasAudioTile)
                    .animation(
                        DSMotion.galleryFade,
                        value: stage.areControlsVisible
                    )
            }
        }
    }

    private var failureWidth: CGFloat {
        320
    }

    private var failure: some View {
        VStack(spacing: .space16) {
            DSNote(
                stage.isBlockedByClientCertificate
                    ? L10n.Media.clientCertificateUnsupported
                    : L10n.Archive.openFailed,
                kind: .error
            )
            VStack(spacing: .space8) {
                if !stage.isBlockedByClientCertificate {
                    Button(L10n.Common.retry) {
                        controller.stop()
                        controller.start(url: url, cookies: cookies)
                    }
                    .buttonStyle(.ds(.primary, width: .full))
                }
                if let onDownload {
                    Button(L10n.UnsupportedPreview.downloadInstead, action: onDownload)
                        .buttonStyle(.ds(.secondary, width: .full))
                }
            }
        }
        .frame(maxWidth: failureWidth)
        .padding(.horizontal, .space16)
        .environment(\.colorScheme, .dark)
    }

    private var hasAudioTile: Bool {
        isAudio
    }

    @ViewBuilder
    private var audioTile: some View {
        if hasAudioTile {
            artwork
        }
    }

    public var body: some View {
        chrome(AnyView(playerStack))
            // Every play start shows the controls, and they stay until a tap hides them.
            .onChange(of: controller.isPlaying) { _, _ in
                stage.playbackChanged()
            }
        #if os(macOS)
            // Space plays and pauses, as a Mac player does; the arrows keep stepping through the folder.
            .regularKeyFocus($isKeyboardFocused)
            .task { isKeyboardFocused = true }
            .onKeyPress(.space) {
                controller.togglePlayPause()
                return .handled
            }
        #endif
            .onAppear {
                if isVideo, !isEmbedded {
                    OrientationLock.shared.unlock()
                }
                // Checked once here, not in init: SwiftUI rebuilds the struct on every parent update.
                let isBlocked = stage.isBlockedByClientCertificate
                    || isStreamBlocked(url)
                stage.streamChecked(isBlocked: isBlocked)
                guard !isBlocked else { return }
                controller.start(url: url, cookies: cookies)
            }
            .onDisappear {
                if isVideo, !isEmbedded {
                    OrientationLock.shared.lock()
                }
                controller.stop()
            }
    }

    private func toggleControls() {
        stage.toggleControls()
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
