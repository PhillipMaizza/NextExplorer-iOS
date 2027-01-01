import CoreModels
@testable import FilesShareLinks
import Testing

struct ShareBadgeTests {
    private func badge(isAnyone: Bool = false, people: Int, unnamed: Int = 0) -> ShareBadge {
        ShareBadge(
            id: "share",
            isAnyone: isAnyone,
            people: (0 ..< people).map { SharePerson(id: "\($0)", name: "Person \($0)") },
            unnamedCount: unnamed,
            expiry: nil
        )
    }

    @Test(arguments: [
        (false, 1, 0, true),
        (false, 0, 1, true),
        (false, 2, 0, false),
        (false, 1, 1, false),
        (false, 0, 0, false),
        (true, 1, 0, false),
    ])
    func singleRecipientNeedsExactlyOneNonPublicRecipient(
        isAnyone: Bool, people: Int, unnamed: Int, expected: Bool
    ) {
        #expect(badge(isAnyone: isAnyone, people: people, unnamed: unnamed).hasSingleRecipient == expected)
    }
}
