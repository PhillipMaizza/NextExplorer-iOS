@testable import FilesSupport
import Testing

struct ThumbnailPendingDelayTests {
    @Test("The server's wait is used between half a second and ten, and two seconds without one", arguments: [
        (nil as Duration?, Duration.seconds(2)),
        (.seconds(-60), .milliseconds(500)),
        (.milliseconds(-1), .milliseconds(500)),
        (.zero, .milliseconds(500)),
        (.milliseconds(499), .milliseconds(500)),
        (.milliseconds(500), .milliseconds(500)),
        (.milliseconds(1500), .milliseconds(1500)),
        (.seconds(10), .seconds(10)),
        (.milliseconds(10001), .seconds(10)),
        (.seconds(86400), .seconds(10)),
    ])
    func theWaitStaysWithinItsLimits(asked: Duration?, expected: Duration) {
        #expect(ThumbnailImage.pendingDelay(asked: asked) == expected)
    }
}
