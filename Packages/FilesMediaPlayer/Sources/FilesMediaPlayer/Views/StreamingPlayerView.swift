import AVKit
import DesignSystem
import SwiftUI

/// Full screen video/audio player for `FileItem.isStreamableMedia` files that AVFoundation can
/// decode. Plays directly from a URL (`FilesClient.previewURL`, the same Range seekable
/// `GET /api/preview` the web client scrubs, or a local file for a pinned/offline copy) rather than
/// downloading the whole file first.
///
/// Buffering and failure are driven off real `AVPlayer` state (`status`, `timeControlStatus`), not a
/// single "has it started" flag, so the spinner tracks actual stalls and a codec AVFoundation can't
/// decode reports back through `onPlaybackFailed` for the host to fall back to libvlc.
public struct StreamingPlayerView<Poster: View, Chrome: View>: View {
    private let player: AVPlayer
    private let isVideo: Bool
    /// Called once if AVFoundation fails to load/decode this URL, so `VideoPlayerHost` can swap in
    /// `VLCPlayerView` for the same file. `nil` when there is no fallback (the error is shown here).
    private let onPlaybackFailed: (() -> Void)?
    private let onTearDown: () -> Void
    /// Inside the gallery: the gallery draws the bars and owns rotation, so the player shows only
    /// the video.
    private let isEmbedded: Bool
    private let poster: Poster
    private let chrome: (AnyView, Binding<PlaybackSpeed>?) -> Chrome

    private enum Stage {
        case preparing
        case started
        case failed

        var playerOpacity: Double {
            switch self {
            case .started: 1
            case .preparing, .failed: 0
            }
        }
    }

    @State private var stage = Stage.preparing
    @State private var timeControlStatus: AVPlayer.TimeControlStatus = .paused
    @State private var speed = PlaybackSpeed.normal

    public init(
        player: AVPlayer,
        isVideo: Bool,
        onPlaybackFailed: (() -> Void)? = nil,
        onTearDown: @escaping () -> Void,
        isEmbedded: Bool = false,
        @ViewBuilder poster: () -> Poster,
        @ViewBuilder chrome: @escaping (AnyView, Binding<PlaybackSpeed>?) -> Chrome
    ) {
        self.player = player
        self.isVideo = isVideo
        self.onPlaybackFailed = onPlaybackFailed
        self.onTearDown = onTearDown
        self.isEmbedded = isEmbedded
        self.poster = poster()
        self.chrome = chrome
    }

    /// The spinner shows while the player is waiting to fill its buffer, and before the first frame
    /// while the asset is still loading, but never once playback is actually under way.
    private var isBuffering: Bool {
        guard stage != .started else { return timeControlStatus == .waitingToPlayAtSpecifiedRate }
        return true
    }

    public var body: some View {
        chrome(AnyView(playerStack), hasSystemSpeedButton ? nil : $speed)
            .onReceive(player.publisher(for: \.rate)) { rate in
                if rate != 0, stage == .preparing {
                    stage = .started
                }
            }
            .onReceive(player.publisher(for: \.defaultRate)) { rate in
                if let chosen = PlaybackSpeed(rawValue: rate), chosen != speed {
                    speed = chosen
                }
            }
            .onChange(of: speed) { _, speed in
                player.defaultRate = speed.rawValue
                if player.rate != 0 {
                    player.rate = speed.rawValue
                }
            }
            .onReceive(player.publisher(for: \.timeControlStatus)) { status in
                timeControlStatus = status
            }
            .onReceive(player.publisher(for: \.status)) { status in
                if status == .failed {
                    reportFailureOnce()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { _ in
                reportFailureOnce()
            }
            .onAppear {
                // Only video gets free rotation; an audio only stream stays locked to portrait.
                if isVideo, !isEmbedded {
                    OrientationLock.shared.unlock()
                }
                // `setCategory` can block; AVFoundation warns against calling it synchronously on the
                // main thread while a session may already be active. `play()` stays on the main actor
                // for `VideoPlayer` to observe it.
                #if os(iOS)
                    Task.detached(priority: .userInitiated) {
                        try? AVAudioSession.sharedInstance().setCategory(.playback)
                    }
                #endif
                player.play()
            }
            .onDisappear {
                if isVideo, !isEmbedded {
                    OrientationLock.shared.lock()
                }
                player.pause()
                onTearDown()
                #if os(iOS)
                    Task.detached(priority: .userInitiated) {
                        try? AVAudioSession.sharedInstance().setCategory(.ambient)
                    }
                #endif
            }
    }

    private var playerStack: some View {
        ZStack {
            VideoPlayer(player: player)
                .ignoresSafeArea()
                .opacity(stage.playerOpacity)
                .allowsHitTesting(stage == .started)

            // A poster frame before playback starts, matching the web client's `<video poster>`,
            // rather than a blank black rectangle. Keyed on "has playback ever started", not "is
            // playing now": the latter would bring the poster back over a paused frame.
            if stage != .started {
                poster
            }

            if isBuffering {
                DSSpinner()
                    .tint(Color.white)
                    .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }

    /// Report a decode/load failure exactly once, so the host swaps to the libvlc player. Guarded so
    /// the several failure signals (status, failed to end notification) don't fire it repeatedly.
    private var hasSystemSpeedButton: Bool {
        if #available(iOS 27, macOS 27, *) {
            return true
        }
        return false
    }

    private func reportFailureOnce() {
        guard stage != .failed, let onPlaybackFailed else { return }
        stage = .failed
        player.pause()
        onPlaybackFailed()
    }
}

#Preview {
    StreamingPlayerView(player: AVPlayer(), isVideo: true, onTearDown: {}) {
        EmptyView()
    } chrome: { player, _ in
        player
    }
}
