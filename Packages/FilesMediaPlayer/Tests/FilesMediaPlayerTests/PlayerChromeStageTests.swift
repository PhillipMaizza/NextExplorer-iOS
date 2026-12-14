@testable import FilesMediaPlayer
import Testing

struct PlayerChromeStageTests {
    @Test("A tap flips the controls, never past a blocked stream", arguments: [
        (PlayerChromeStage.controlsShown, PlayerChromeStage.controlsHidden),
        (.controlsHidden, .controlsShown),
        (.blockedByClientCertificate, .blockedByClientCertificate),
    ])
    func playerTap(from: PlayerChromeStage, expected: PlayerChromeStage) {
        var stage = from
        stage.toggleControls()
        #expect(stage == expected)
    }

    @Test("Play or pause brings hidden controls back and leaves the rest", arguments: [
        (PlayerChromeStage.controlsShown, PlayerChromeStage.controlsShown),
        (.controlsHidden, .controlsShown),
        (.blockedByClientCertificate, .blockedByClientCertificate),
    ])
    func playerPlayback(from: PlayerChromeStage, expected: PlayerChromeStage) {
        var stage = from
        stage.playbackChanged()
        #expect(stage == expected)
    }

    @Test("Each appear checks the stream again and unblocks a clear one", arguments: [
        (PlayerChromeStage.controlsShown, true, PlayerChromeStage.blockedByClientCertificate),
        (.controlsHidden, true, .blockedByClientCertificate),
        (.blockedByClientCertificate, true, .blockedByClientCertificate),
        (.controlsShown, false, .controlsShown),
        (.controlsHidden, false, .controlsHidden),
        (.blockedByClientCertificate, false, .controlsShown),
    ])
    func playerStreamChecked(from: PlayerChromeStage, isBlocked: Bool, expected: PlayerChromeStage) {
        var stage = from
        stage.streamChecked(isBlocked: isBlocked)
        #expect(stage == expected)
    }
}
