import AVFoundation
@testable import FilesMediaPlayer
import Foundation
import Testing

@MainActor
struct PlaybackFailureTests {
    @Test("A file that cannot be loaded is reported, so the other player can take over", .timeLimit(.minutes(1)))
    func anItemThatCannotLoadIsReported() async {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("no such video.mp4")
        let player = AVPlayer(url: missing)

        var reported = false
        for await _ in player.playbackFailures.values {
            reported = true
            break
        }
        #expect(reported)
    }

    @Test("Only the player's own video counts when one breaks off")
    func anotherPlayersFailureIsIgnored() {
        let own = AVPlayerItem(asset: AVMutableComposition())
        let other = AVPlayerItem(asset: AVMutableComposition())
        let player = AVPlayer(playerItem: own)
        var reports = 0
        let subscription = player.playbackFailures.sink { reports += 1 }

        NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: other)
        #expect(reports == 0)
        NotificationCenter.default.post(name: .AVPlayerItemFailedToPlayToEndTime, object: own)
        #expect(reports == 1)
        subscription.cancel()
    }
}
