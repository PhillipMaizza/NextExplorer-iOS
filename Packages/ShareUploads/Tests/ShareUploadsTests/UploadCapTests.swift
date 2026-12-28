import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils

@Suite("Maximum upload size")
struct UploadCapTests {
    private struct LegacyDefaults: Codable {
        let folderPath: String
        let shouldUploadWithoutAsking: Bool
    }

    @Test("No maximum, saved as nothing or as 0, allows any size", arguments: [nil, 0] as [Int?])
    func noMaximumAllowsAnySize(megabytes: Int?) {
        #expect(UploadDefaults(maxUploadMegabytes: megabytes).allows(bytes: .max))
    }

    @Test("A file of exactly the maximum is allowed and one byte more is not", arguments: [
        (Int64(1_048_576), true), (1_048_577, false),
    ])
    func theMaximumIsExact(bytes: Int64, isAllowed: Bool) {
        #expect(UploadDefaults(maxUploadMegabytes: 1).allows(bytes: bytes) == isAllowed)
    }

    @Test("Settings saved before the maximum existed keep their folder and have no limit")
    func olderSettingsStillLoad() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let legacy = LegacyDefaults(folderPath: SampleName.photos, shouldUploadWithoutAsking: true)
        try harness.defaults.set(
            JSONEncoder().encode([TestAccountID.alice: legacy]), forKey: UploadDefaultsClient.storageKey
        )

        let loaded = UploadDefaultsClient.live(defaults: harness.defaults).load(TestAccountID.alice)

        #expect(loaded == UploadDefaults(folderPath: SampleName.photos, shouldUploadWithoutAsking: true))
    }

    @Test("A shared file one byte over is refused with nothing left on disk, sent now or kept for the app", arguments: [
        Int64.max, 1,
    ])
    func aSharedFileOverTheMaximumIsRefused(deferralBytes: Int64) throws {
        let kept = FileManager.default.temporaryDirectory.appendingPathComponent(TestID.name(), isDirectory: true)
        defer { try? FileManager.default.removeItem(at: kept) }
        let store = DeferredUploads(root: kept)
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        let over = harness.root.appendingPathComponent(TestID.name())
        let exact = harness.root.appendingPathComponent(TestID.name())
        try Data(count: 1_048_577).write(to: over)
        try Data(count: 1_048_576).write(to: exact)
        UploadDefaultsClient.live(defaults: harness.defaults)
            .save(Harness.credentials.accountID, UploadDefaults(maxUploadMegabytes: 1))
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: SampleName.photos)
        batch.deferralBytes = deferralBytes

        #expect(throws: ShareUploadError.overLimit) {
            try batch.envelope(for: over, fileName: TestFile.binary)
        }
        #expect(FileManager.default.names(in: batch.directory).isEmpty)
        #expect(store.isEmpty)

        #expect(try batch.envelope(for: exact, fileName: TestFile.binary).fileName == TestFile.binary)
    }

    @Test("Another account's maximum does not apply")
    func theMaximumIsPerAccount() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        UploadDefaultsClient.live(defaults: harness.defaults)
            .save(TestUser.someoneElse, UploadDefaults(maxUploadMegabytes: 1))

        let batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: SampleName.photos)

        #expect(batch.uploadDefaults == UploadDefaults())
    }
}
