import CoreModels
@testable import FilesShareLinks
import FilesSupportTestSupport
import Testing

struct ShareUserMatchingTests {
    private let users: [User] = [.janeDoeFixture, .jamieFixture]

    @Test(arguments: [
        ("", ["1", "u2"]),
        ("   ", ["1", "u2"]),
        ("JAMIE", ["u2"]),
        (" jane ", ["1"]),
        ("example.com", ["1", "u2"]),
        ("jamie@", ["u2"]),
        ("nobody", []),
    ])
    func aQueryMatchesNameUsernameOrEmailIgnoringCaseAndEdgeSpaces(query: String, ids: [String]) {
        #expect(users.matching(query).map(\.id) == ids)
    }
}
