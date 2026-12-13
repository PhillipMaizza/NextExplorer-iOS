@testable import FilesFeature
@testable import FilesSupport
import Testing

struct ThumbnailPendingDelayTests {
    @Test("Without a request from the server the thumbnail is asked again after two seconds")
    func defaultsToTwoSeconds() {
        #expect(ThumbnailImage.pendingDelay(asked: nil) == .seconds(2))
    }

    @Test("What the server asks for is used when it is reasonable, both bounds included", arguments: [
        Duration.milliseconds(500), .milliseconds(1500), .seconds(10),
    ])
    func usesWhatTheServerAsked(asked: Duration) {
        #expect(ThumbnailImage.pendingDelay(asked: asked) == asked)
    }

    @Test("A short, zero or negative wait cannot make the app ask in a tight loop", arguments: [
        Duration.milliseconds(499), .zero, .milliseconds(-1), .seconds(-60),
    ])
    func neverBelowHalfASecond(asked: Duration) {
        #expect(ThumbnailImage.pendingDelay(asked: asked) == .milliseconds(500))
    }

    @Test("A huge wait cannot park the thumbnail for good", arguments: [Duration.milliseconds(10001), .seconds(86400)])
    func neverAboveTenSeconds(asked: Duration) {
        #expect(ThumbnailImage.pendingDelay(asked: asked) == .seconds(10))
    }
}
