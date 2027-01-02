import AVFoundation
@testable import FilesPreview
import Foundation
import Testing
import TestUtils

@MainActor
struct StreamingPlaybackTests {
    private enum Constants {
        static let remoteURL = "\(TestHost.serverURLString)/api/preview?path=Media/clip.mp4"
    }

    @Test
    func aLocalFilePlaysFromThatFileAndLetsAVFoundationManageStalls() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(TestID.name()).mp4")
        let playback = StreamingPlayback(url: url, fileExtension: TestKind.video)

        let asset = try #require(playback.player.currentItem?.asset as? AVURLAsset)

        #expect(asset.url == url)
        #expect(playback.player.automaticallyWaitsToMinimizeStalling)
    }

    @Test
    func aRemoteURLWithoutAnInstalledCertificateStreamsStraightFromThatURL() throws {
        let url = try #require(URL(string: Constants.remoteURL))
        let playback = StreamingPlayback(url: url, fileExtension: TestKind.video)

        let asset = try #require(playback.player.currentItem?.asset as? AVURLAsset)

        #expect(asset.url == url)
        #expect(playback.player.automaticallyWaitsToMinimizeStalling)
    }

    @Test
    func thePlayerIsBuiltOnceAndStaysTheSameAfterTearDown() throws {
        let url = try #require(URL(string: Constants.remoteURL))
        let playback = StreamingPlayback(url: url, fileExtension: TestKind.video)

        let first = playback.player
        playback.tearDown()

        #expect(playback.player === first)
    }
}
