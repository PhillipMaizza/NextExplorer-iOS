import CoreModels
import Dependencies
@testable import FilesServerSettings
import Foundation
import Testing
import TestUtils

extension APITokensFeatureTests {
    @Test("Expired tokens leave the list for a section of their own, in the order the server gave")
    func expiredTokensGetTheirOwnSection() throws {
        let state = APITokensFeature.State(serverURL: serverURL, tokens: [nightly, backup])
        let expiry = try #require(nightly.expiresAt.flatMap(ServerTimestamp.date(from:)))
        let before = withDependencies { $0.date = .constant(MockDate.date) } operation: { state.tokenSections }
        let after = withDependencies { $0.date = .constant(expiry) } operation: { state.tokenSections }
        #expect(before.usable == [nightly, backup])
        #expect(before.expired.isEmpty)
        #expect(after.usable == [backup])
        #expect(after.expired == [nightly])
    }

    @Test
    func anErrorOfTheOpenFormStaysInTheForm() {
        let store = makeStore(initial: {
            $0.createForm = .init()
            $0.errorMessage = TestFailure.offline
        })

        #expect(store.state.changeFailure == nil)
    }
}
