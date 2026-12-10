@testable import DesignSystem
import Localization
import Testing
import TestUtils

struct PersonalSpaceTrailTests {
    @Test("A received share's code never shows: its root reads as Shared with Me")
    func receivedShareHidesItsCode() {
        #expect(PersonalSpace.folderTitle(TestPath.receivedShare) == L10n.Shared.sharedWithMe)
        #expect(
            PersonalSpace.trail("\(TestPath.receivedShare)/\(TestFolder.docs)")
                == PathTrail.text("\(L10n.Shared.sharedWithMe)/\(TestFolder.docs)")
        )
    }

    @Test(
        "A received share with a known name reads Shared with Me, then that name; others skip it",
        arguments: [
            (
                "\(TestPath.receivedShare)/\(TestFolder.docs)",
                "\(L10n.Shared.sharedWithMe)/\(TestFolder.holiday)/\(TestFolder.docs)",
                TestFolder.docs
            ),
            (TestPath.receivedShare, "\(L10n.Shared.sharedWithMe)/\(TestFolder.holiday)", TestFolder.holiday),
            (
                "\(TestPath.otherReceivedShare)/\(TestFolder.docs)",
                "\(L10n.Shared.sharedWithMe)/\(TestFolder.docs)",
                TestFolder.docs
            ),
        ]
    )
    func receivedShareShowsItsName(path: String, trail: String, title: String) {
        let names = [TestPath.receivedShare: TestFolder.holiday]
        #expect(PersonalSpace.trail(path, shareNames: names) == PathTrail.text(trail))
        #expect(PersonalSpace.folderTitle(path, shareNames: names) == title)
    }

    @Test("The personal space still reads as My Files")
    func personalSpace() {
        #expect(PersonalSpace.folderTitle(TestPath.personalSpace) == L10n.Browse.myFiles)
        #expect(PersonalSpace.trail(TestPath.personalDocs) == PathTrail.text("\(L10n.Browse.myFiles)/Docs"))
    }
}
