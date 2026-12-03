import CoreModels
import DesignSystem
@testable import FilesFeature
import Localization
import Testing
import TestUtils

struct ShareDisplayTests {
    @Test(arguments: [
        (
            ShareTarget.anyone,
            L10n.Shared.noAccountNeeded,
            L10n.Shared.publicLink,
            L10n.Shared.anyoneWithLink,
            L10n.Shared.filterAnyone
        ),
        (
            .users,
            L10n.CreateShare.summarySpecificPeople,
            L10n.Shared.people,
            TestAccount.username,
            TestAccount.username
        ),
    ])
    func targetCopy(target: ShareTarget, created: String, list: String, audience: String, status: String) {
        #expect(target.createdDetail == created)
        #expect(target.listTitle == list)
        #expect(target.audienceTitle(people: TestAccount.username) == audience)
        #expect(target.statusAudience(people: TestAccount.username) == status)
    }

    @Test(arguments: [
        (ShareAccessMode.readonly, L10n.Shared.viewOnly),
        (.readwrite, L10n.Shared.canEdit),
    ])
    func accessLabel(mode: ShareAccessMode, label: String) {
        #expect(mode.shareLabel == label)
    }

    @Test(arguments: [
        (SharedFeature.Segment.byMe, L10n.Shared.emptyByMe),
        (.withMe, L10n.Shared.emptyWithMe),
    ])
    func segmentEmptyMessage(segment: SharedFeature.Segment, message: String) {
        #expect(segment.emptyMessage == message)
    }

    @Test(arguments: [
        (SharedFeature.Segment.byMe, ListGuide.sharedByMe),
        (.withMe, .sharedWithMe),
    ])
    func segmentGuide(segment: SharedFeature.Segment, guide: ListGuide) {
        #expect(segment.guide == guide)
    }

    @Test(arguments: [
        (SharedFeature.ExpiryNotice?.none, false),
        (.daysLeft(3), false),
        (.expired, true),
    ])
    func onlyExpiredLinksReadAsErrors(notice: SharedFeature.ExpiryNotice?, isError: Bool) {
        switch notice.statusStyle {
        case .error: #expect(isError)
        case .secondary: #expect(!isError)
        default: Issue.record("Expiry status must read as secondary or error")
        }
    }

    @Test(arguments: [
        (SharedFeature.ExpiryNotice?.none, 1.0),
        (.daysLeft(3), 1.0),
        (.expired, Double.opacityDim),
    ])
    func expiredBadgesDim(expiry: SharedFeature.ExpiryNotice?, opacity: Double) {
        #expect(expiry.badgeOpacity == opacity)
    }
}
