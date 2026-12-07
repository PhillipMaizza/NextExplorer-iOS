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
}
