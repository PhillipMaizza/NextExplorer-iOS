@testable import DesignSystem
import Localization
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

    @Test("VoiceOver hears why something failed, not only that it did", arguments: [
        (nil as String?, TestToast.saved),
        (TestFailure.serverDown, "\(TestToast.saved)\n\(TestFailure.serverDown)"),
    ])
    func theReasonIsAnnounced(reason: String?, spoken: String) {
        #expect(DSToastMessage.notice(TestToast.saved, reason: reason, style: .failure).announcement == spoken)
    }
}

@Suite("SortIndicator")
struct SortIndicatorTests {
    @Test("A sorted table header says its direction, an unsorted one says nothing", arguments: [
        (SortIndicator.ascending, L10n.Sort.ascending),
        (.descending, L10n.Sort.descending),
        (.none, ""),
    ])
    func theDirectionIsSpoken(indicator: SortIndicator, spoken: String) {
        #expect(indicator.accessibilityValue == spoken)
    }
}
