import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils

@Suite("Launch folder")
struct LaunchFolderClientTests {
    @Test("Each account keeps its own folder, cleared by saving none")
    func perAccount() throws {
        let suite = "LaunchFolderClientTests-\(TestID.uuid().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = LaunchFolderClient.live(defaults: defaults)

        client.save(TestValue.first, SampleName.photos)
        client.save(TestValue.second, TestFolder.docs)
        #expect(client.load(TestValue.first) == SampleName.photos)
        #expect(client.load(TestValue.second) == TestFolder.docs)

        client.save(TestValue.first, nil)
        #expect(client.load(TestValue.first) == nil)
        #expect(client.load(TestValue.second) == TestFolder.docs)
    }

    @Test("Signed out accounts lose their folder")
    func retainsSignedIn() throws {
        let suite = "LaunchFolderClientTests-\(TestID.uuid().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let client = LaunchFolderClient.live(defaults: defaults)

        client.save(TestValue.first, SampleName.photos)
        client.save(TestValue.second, TestFolder.docs)
        client.retain([TestValue.second])
        #expect(client.load(TestValue.first) == nil)
        #expect(client.load(TestValue.second) == TestFolder.docs)

        client.retain([])
        #expect(client.load(TestValue.second) == nil)
    }
}
