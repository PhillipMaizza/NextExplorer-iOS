import CoreModels
@testable import FilesServerSettings
import FilesSupport
import Testing
import TestUtils

struct UserDisplayLabelTests {
    private func user(displayName: String?) -> User {
        User(id: "u1", username: TestUser.jdoe, email: TestUser.janeEmail, displayName: displayName)
    }

    @Test(arguments: ["", " ", "\n\t "])
    func aBlankDisplayNameFallsBackToTheUsernameInsteadOfRenderingNothing(blank: String) {
        #expect(user(displayName: blank).displayLabel == TestUser.jdoe)
    }
}
