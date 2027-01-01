import CoreModels
@testable import FilesClient
import Foundation
import Testing
import TestUtils

struct UploadResumeLinksTests {
    @Test
    func forgettingDropsEverySavedLinkAndNothingElse() throws {
        let suite = TestID.defaultsSuite()
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let link = TusResumeMemory(
            serverURL: TestHost.serverURL, scope: TestAccountID.alice, destination: TestFolder.inbox,
            fileName: SampleName.notesText, fingerprint: TestETag.first, defaults: defaults
        )
        link.uploadURL = TestHost.serverURL
        defaults.set(true, forKey: TestValue.other)

        UploadResumeLinks.forgetAll(in: defaults)

        #expect(link.uploadURL == nil)
        #expect(defaults.bool(forKey: TestValue.other))
    }

    @Test
    func anEditThatKeepsTheSizeChangesTheFingerprint() throws {
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name())
        defer { try? FileManager.default.removeItem(at: fileURL) }
        try Data("abcd".utf8).write(to: fileURL)
        let before = try TusResumeMemory.fingerprint(of: fileURL, size: 4)
        try FileManager.default.setAttributes(
            [.modificationDate: MockDate.date.addingTimeInterval(60)], ofItemAtPath: fileURL.path
        )

        #expect(try TusResumeMemory.fingerprint(of: fileURL, size: 4) != before)
        #expect(try TusResumeMemory.fingerprint(of: fileURL, size: 4) == TusResumeMemory.fingerprint(
            of: fileURL,
            size: 4
        ))
    }
}
