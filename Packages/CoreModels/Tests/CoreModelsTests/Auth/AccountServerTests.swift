@testable import CoreModels
import Foundation
import Testing
import TestUtils

@Suite("AccountServer")
struct AccountServerTests {
    @Test("servers group accounts by server, the active account's server and name first")
    func serversGroupActiveFirst() throws {
        let first = try #require(URL(string: TestHost.firstServerURLString))
        let second = try #require(URL(string: TestHost.secondServerURLString))
        let accounts = [
            AccountSummary(id: "1", username: TestUser.alice, serverURL: first, isActive: false),
            AccountSummary(id: "2", username: TestUser.bob, serverURL: second, isActive: false),
            AccountSummary(id: "3", username: TestUser.jane, serverURL: second, isActive: true),
        ]

        #expect(accounts.servers == [
            AccountServer(serverURL: second, accountNames: [TestUser.jane, TestUser.bob]),
            AccountServer(serverURL: first, accountNames: [TestUser.alice]),
        ])
        #expect(accounts.servers.first?.host == TestHost.secondServer)
    }
}
