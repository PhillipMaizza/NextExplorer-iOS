import CoreModels
@testable import FilesFeature
import FilesSupportTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseAccountCaptionTests {
    private func account(_ name: String, isActive: Bool) -> AccountSummary {
        AccountSummary(id: name, username: name, serverURL: TestHost.serverURL, isActive: isActive)
    }

    @Test("Browse names the account and its server only when there is another account")
    func caption() {
        let state = BrowseFixtures.state()
        #expect(state.accountCaption == nil)

        state.$accounts.withLock { $0 = [account(TestUser.alice, isActive: true)] }
        #expect(state.accountCaption == nil)

        state.$accounts.withLock { $0.append(account(TestUser.bob, isActive: false)) }
        #expect(state.accountCaption == "\(TestUser.alice), \(TestHost.server)")
    }
}
