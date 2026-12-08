import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils

@Suite("Launch folder")
struct LaunchFolderClientTests {
    private enum Constants {
        static let firstAccount = TestValue.first
        static let secondAccount = TestValue.second
    }

    @Test("Each account keeps its own folder, cleared by saving none")
    func perAccount() throws {
        let suite = "LaunchFolderClientTests-\(TestID.uuid().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = LaunchFolderClient.live(defaults: defaults)

        client.save(Constants.firstAccount, SampleName.photos)
        client.save(Constants.secondAccount, TestFolder.docs)
        #expect(client.load(Constants.firstAccount) == SampleName.photos)
        #expect(client.load(Constants.secondAccount) == TestFolder.docs)

        client.save(Constants.firstAccount, nil)
        #expect(client.load(Constants.firstAccount) == nil)
        #expect(client.load(Constants.secondAccount) == TestFolder.docs)
    }

    @Test("Signed out accounts lose their folder")
    func retainsSignedIn() throws {
        let suite = "LaunchFolderClientTests-\(TestID.uuid().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = LaunchFolderClient.live(defaults: defaults)

        client.save(Constants.firstAccount, SampleName.photos)
        client.save(Constants.secondAccount, TestFolder.docs)
        client.retain([Constants.secondAccount])
        #expect(client.load(Constants.firstAccount) == nil)
        #expect(client.load(Constants.secondAccount) == TestFolder.docs)

        client.retain([])
        #expect(client.load(Constants.secondAccount) == nil)
    }
}
