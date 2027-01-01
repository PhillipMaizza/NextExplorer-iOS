@testable import DesignSystem
import Testing
import TestUtils

@Suite("DSToastNotice")
struct DSToastNoticeTests {
    @Test("the serial restarts at one without a previous notice and counts up after one", arguments: [
        (nil as DSToastNotice?, 1),
        (DSToastNotice(TestToast.saved, serial: 4), 5),
    ])
    func serialFollowsPrevious(previous: DSToastNotice?, serial: Int) {
        #expect(DSToastNotice(TestToast.saved, after: previous) == DSToastNotice(TestToast.saved, serial: serial))
    }
}
