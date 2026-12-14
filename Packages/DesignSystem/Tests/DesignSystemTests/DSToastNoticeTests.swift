@testable import DesignSystem
import Testing

@Suite("DSToastNotice")
struct DSToastNoticeTests {
    @Test("the serial restarts at one without a previous notice and counts up after one", arguments: [
        (nil as DSToastNotice?, 1),
        (DSToastNotice("Saved", serial: 4), 5),
    ])
    func serialFollowsPrevious(previous: DSToastNotice?, serial: Int) {
        #expect(DSToastNotice("Saved", after: previous) == DSToastNotice("Saved", serial: serial))
    }

    @Test("the same text with another serial is a different notice")
    func serialDistinguishes() {
        #expect(DSToastNotice("Saved", serial: 1) != DSToastNotice("Saved", serial: 2))
    }
}
