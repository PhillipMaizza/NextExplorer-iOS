import Combine
import Dependencies
import Foundation
import VLCKitSPM

private enum Constants {
    /// libvlc network cache depth for remote streams. Deeper than the shallow default so large videos
    /// buffer and seek smoothly.
    static let networkCachingMilliseconds = 3000
}

/// One audio or subtitle track libvlc reports for the open media.
struct VLCTrackChoice: Equatable, Identifiable {
    let id: Int32
    let name: String
}

/// Bridges `VLCMediaPlayer` (delegate/KVO, ObjC) into observable SwiftUI state and owns the
/// player for the view's lifetime. `@MainActor`, so it's `Sendable`: libvlc fires its delegate
/// callbacks on a background thread, and each hops back to the main actor before touching the
/// player or published state.
@MainActor
final class VLCPlaybackController: NSObject, ObservableObject, VLCMediaPlayerDelegate {
    let player = VLCMediaPlayer()

    enum Status {
        case buffering
        case ready
        case failed
    }

    @Published var isPlaying = false
    @Published var status = Status.buffering
    @Published var position: Float = 0
    @Published var elapsedText = "0:00"
    @Published var durationText = "0:00"
    @Published var remainingText = "0:00"
    @Published var speed = PlaybackSpeed.normal {
        didSet { player.rate = speed.rawValue }
    }

    @Published var audioTracks: [VLCTrackChoice] = []
    @Published var subtitleTracks: [VLCTrackChoice] = []
    @Published var selectedAudioID: Int32 = -1
    @Published var selectedSubtitleID: Int32 = -1

    /// While the user drags the scrubber, ignore incoming time updates so the thumb doesn't
    /// fight the drag.
    private var isScrubbing = false

    @Dependency(\.clientCertificateClient) private var certificates

    func isBlockedByClientCertificate(_ url: URL) -> Bool {
        !url.isFileURL && certificates.hasCertificate(url)
    }

    override init() {
        super.init()
        player.delegate = self
    }

    /// Point the player at the media and start playback. Remote URLs get the session cookie and a
    /// network cache so seeking/buffering behaves; local files (archive entries) need neither.
    func start(url: URL) {
        let media = VLCMedia(url: url)
        if !url.isFileURL {
            // A deeper network cache smooths playback and seeking on large remote streams, where
            // the default was too shallow and stuttered.
            media.addOption(":network-caching=\(Constants.networkCachingMilliseconds)")
            media.addOption(":http-reconnect")
            // libvlc has no http cookie option; its http access reads only the per media
            // cookie jar, which must be populated before play(). Feed each session cookie as a
            // Set-Cookie value scoped to the request host.
            let cookies = HTTPCookieStorage.appSession.cookies(for: url) ?? []
            if let host = url.host {
                for cookie in cookies {
                    media.storeCookie("\(cookie.name)=\(cookie.value)", forHost: host, path: cookie.path)
                }
            }
        }
        player.media = media
        player.play()
    }

    func selectAudio(_ id: Int32) {
        player.currentAudioTrackIndex = id
        selectedAudioID = id
    }

    /// A negative id turns subtitles off, as libvlc does.
    func selectSubtitle(_ id: Int32) {
        player.currentVideoSubTitleIndex = id
        selectedSubtitleID = id
    }

    /// The tracks only exist once playback has started, so this runs from the state callback.
    private func refreshTracks() {
        // libvlc lists a Disable entry with a negative id. Audio has no use for it; subtitles keep it as Off.
        let audio = Self.choices(names: player.audioTrackNames, ids: player.audioTrackIndexes).filter { $0.id >= 0 }
        let subtitles = Self.choices(names: player.videoSubTitlesNames, ids: player.videoSubTitlesIndexes)
        if audio != audioTracks {
            audioTracks = audio
        }
        if subtitles != subtitleTracks {
            subtitleTracks = subtitles
        }
        // A current index missing from the list would leave the picker without a selection.
        let currentAudio = player.currentAudioTrackIndex
        selectedAudioID = audio.contains { $0.id == currentAudio } ? currentAudio : (audio.first?.id ?? -1)
        selectedSubtitleID = player.currentVideoSubTitleIndex
    }

    /// Whether the menu has anything to pick: another audio track, or any real subtitle track.
    var hasTrackChoices: Bool {
        Self.hasChoices(audio: audioTracks, subtitles: subtitleTracks)
    }

    static func hasChoices(audio: [VLCTrackChoice], subtitles: [VLCTrackChoice]) -> Bool {
        audio.count > 1 || subtitles.contains { $0.id >= 0 }
    }

    static func choices(names: [Any]?, ids: [Any]?) -> [VLCTrackChoice] {
        guard let names = names as? [String], let ids = ids as? [NSNumber] else { return [] }
        return zip(ids, names).map { VLCTrackChoice(id: $0.int32Value, name: $1) }
    }

    func stop() {
        player.stop()
    }

    func togglePlayPause() {
        if player.isPlaying {
            player.pause()
        } else {
            player.play()
        }
    }

    /// Moves playback by `seconds` (negative goes back), clamped to the media.
    func seek(by seconds: Double) {
        guard let length = player.media?.length.intValue, length > 0 else { return }
        let delta = Float(seconds * 1000 / Double(length))
        scrub(to: min(max(position + delta, 0), 1))
    }

    func setScrubbing(_ scrubbing: Bool) {
        isScrubbing = scrubbing
    }

    func scrub(to value: Float) {
        position = value
        player.position = value
    }

    // MARK: VLCMediaPlayerDelegate

    @objc nonisolated func mediaPlayerStateChanged(_: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            isPlaying = player.isPlaying
            status = if player.state == .error {
                .failed
            } else if player.state == .buffering || player.state == .opening {
                .buffering
            } else {
                .ready
            }
            durationText = player.media?.length.stringValue ?? durationText
            remainingText = player.remainingTime?.stringValue ?? remainingText
            if player.state == .playing {
                if player.rate != speed.rawValue {
                    player.rate = speed.rawValue
                }
                refreshTracks()
            }
        }
    }

    @objc nonisolated func mediaPlayerTimeChanged(_: Notification) {
        Task { @MainActor [weak self] in
            guard let self, !isScrubbing else { return }
            position = player.position
            elapsedText = player.time.stringValue
            remainingText = player.remainingTime?.stringValue ?? remainingText
            durationText = player.media?.length.stringValue ?? durationText
            if status == .buffering {
                status = .ready
            }
        }
    }
}
