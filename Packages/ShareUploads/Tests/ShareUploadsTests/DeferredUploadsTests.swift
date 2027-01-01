import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils

private extension DeferredUploads {
    func stageAndCommit(copying fileURL: URL, fileName: String, accountID: String, destination: String) throws -> URL {
        let partial = try stage(
            copying: fileURL, fileName: fileName, accountID: accountID, destination: destination
        )
        try Self.commit(partial)
        return root.appendingPathComponent(String(partial.lastPathComponent.dropFirst()), isDirectory: true)
    }
}

@Suite("Deferred uploads")
struct DeferredUploadsTests {
    private enum Value {
        static let bigName = "Holiday.mov"
        static let bytes = "0123456789"
    }

    private struct StagingFiles {
        let root: URL
        let source: URL
    }

    private func makeStore() throws -> (store: DeferredUploads, files: StagingFiles) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("DeferredUploadsTests-\(TestID.uuid().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let source = root.appendingPathComponent("source.mov")
        try Data(Value.bytes.utf8).write(to: source)
        try FileManager.default.setAttributes([.modificationDate: MockDate.date], ofItemAtPath: source.path)
        let store = DeferredUploads(root: root.appendingPathComponent("Deferred", isDirectory: true))
        return (store, StagingFiles(root: root, source: source))
    }

    @Test("Pending lists the file in place with its name and destination, and drops folders whose file is gone")
    func pendingListsFilesInPlace() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let folder = try store.stageAndCommit(
            copying: files.source, fileName: Value.bigName, accountID: Harness.credentials.accountID,
            destination: TestPath.photos2026
        )

        let first = store.pending(accountID: Harness.credentials.accountID)
        let again = store.pending(accountID: Harness.credentials.accountID)

        #expect(first == again, "listing never moves anything, so a force quit loses nothing")
        #expect(first.map(\.fileName) == [Value.bigName])
        #expect(first.map(\.destination) == [TestPath.photos2026])
        #expect(first.first.flatMap { try? String(contentsOf: $0.fileURL, encoding: .utf8) } == Value.bytes)

        try FileManager.default.removeItem(at: folder.appendingPathComponent(TestValue.payload))
        #expect(store.pending(accountID: Harness.credentials.accountID).isEmpty)
        #expect(store.isEmpty, "the upload deleted its file, so its folder goes")
    }

    @Test("A kept file is dropped and named a week after the app first tried it, however long it waited before")
    func pendingDropsAFileTriedForAWeek() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let folder = try store.stageAndCommit(
            copying: files.source, fileName: Value.bigName, accountID: Harness.credentials.accountID, destination: ""
        )
        try FileManager.default.setAttributes(
            [.modificationDate: TestClock.reference], ofItemAtPath: folder.appendingPathComponent("meta.json").path
        )
        let day: TimeInterval = 24 * 60 * 60
        var expired: [String] = []
        func pending(afterDays days: Double) -> Int {
            store.pending(accountID: Harness.credentials.accountID, now: TestClock.reference + days * day) {
                expired += $0
            }.count
        }

        #expect(pending(afterDays: 30) == 1)
        #expect(pending(afterDays: 36) == 1)
        #expect(expired.isEmpty)
        #expect(pending(afterDays: 38) == 0)
        #expect(expired == [Value.bigName])
        #expect(store.isEmpty)
    }

    @Test("Another account's files are not listed")
    func pendingIsPerAccount() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        _ = try store.stageAndCommit(
            copying: files.source,
            fileName: Value.bigName,
            accountID: TestAccountID.someoneElse,
            destination: ""
        )

        #expect(store.pending(accountID: Harness.credentials.accountID).isEmpty)
        #expect(!store.isEmpty)
    }

    @Test("A name that tries to leave the destination folder is cut to its last component")
    func pendingCutsTraversalNames() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        _ = try store.stageAndCommit(
            copying: files.source, fileName: "../../evil.mov", accountID: Harness.credentials.accountID, destination: ""
        )

        #expect(store.pending(accountID: Harness.credentials.accountID).map(\.fileName) == ["evil.mov"])
    }

    @Test("Signing out deletes the files of accounts that left and keeps the others")
    func discardKeepsStayingAccounts() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        _ = try store.stageAndCommit(
            copying: files.source,
            fileName: Value.bigName,
            accountID: TestAccountID.someoneElse,
            destination: ""
        )
        _ = try store.stageAndCommit(
            copying: files.source, fileName: Value.bigName, accountID: Harness.credentials.accountID, destination: ""
        )

        store.discard(keepingAccounts: [Harness.credentials.accountID])

        let left = store.pending(accountID: TestAccountID.someoneElse)
        let kept = store.pending(accountID: Harness.credentials.accountID)
        #expect(left.isEmpty)
        #expect(kept.count == 1)
    }

    @Test("A half written folder is never claimed, and goes once it is old")
    func partialFoldersAreIgnored() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let partial = store.root.appendingPathComponent(".half", isDirectory: true)
        try FileManager.default.createDirectory(at: partial, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.modificationDate: TestClock.reference], ofItemAtPath: partial.path)

        #expect(store.pending(accountID: Harness.credentials.accountID, now: TestClock.reference).isEmpty)
        store.discard(keepingAccounts: [], now: TestClock.reference)
        #expect(FileManager.default.fileExists(atPath: partial.path), "a young one may still be filling")
        store.discard(keepingAccounts: [], now: TestClock.reference.addingTimeInterval(2 * 60 * 60))
        #expect(!FileManager.default.fileExists(atPath: partial.path))
    }

    @Test(
        "A copy left by an extension that was killed goes a day later, not while its sheet may still be open",
        arguments: [
            (23, 1),
            (25, 0),
        ]
    )
    func abandonedCopiesGoAfterADay(hours: TimeInterval, kept: Int) throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let partial = try store.stage(
            copying: files.source, fileName: Value.bigName, accountID: Harness.credentials.accountID, destination: ""
        )
        try FileManager.default.setAttributes([.modificationDate: TestClock.reference], ofItemAtPath: partial.path)

        _ = store.pending(accountID: Harness.credentials.accountID, now: TestClock.reference + hours * 60 * 60)

        #expect(FileManager.default.names(in: store.root).count == kept)
    }

    @Test("A file over the limit is kept whole for the app and an under limit one still gets an envelope")
    func batchDefersOnlyBigFiles() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestPath.photos2026)
        batch.deferralBytes = Int64(Value.bytes.utf8.count) - 1

        try batch.add(batch.envelope(for: files.source, fileName: Value.bigName))
        batch.deferralBytes = Int64(Value.bytes.utf8.count)
        try batch.add(batch.envelope(for: files.source, fileName: TestFile.capitalReportPDF))

        #expect(batch.count == 2)
        #expect(batch.staged.map(\.fileName) == [TestFile.capitalReportPDF])
        #expect(batch.deferredCount == 1)
    }

    @Test("A batch of only big files sends nothing, tells the user and leaves no batch folder")
    func startWithOnlyDeferredFiles() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestPath.photos2026)
        batch.deferralBytes = 1
        try batch.add(batch.envelope(for: files.source, fileName: Value.bigName))

        try harness.uploader.start(batch)

        #expect(harness.starter.started.isEmpty)
        #expect(!harness.exists(batch.directory))
        #expect(harness.center.requests.map(\.identifier) == [UploadNotificationIdentifier.deferredNotification])
    }

    @Test("The app is offered a big file only once the share starts, never while the sheet still prepares it")
    func aBigFileWaitsForTheShareToStart() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestPath.photos2026)
        batch.deferralBytes = 1
        try batch.add(batch.envelope(for: files.source, fileName: Value.bigName))
        #expect(store.pending(accountID: Harness.credentials.accountID).isEmpty)

        try harness.uploader.start(batch)

        #expect(store.pending(accountID: Harness.credentials.accountID).map(\.fileName) == [Value.bigName])
    }

    @Test("Cancelling the share takes the files kept for the app out too")
    func discardingABatchDeletesItsKeptFiles() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestPath.photos2026)
        batch.deferralBytes = 1
        try batch.add(batch.envelope(for: files.source, fileName: Value.bigName))
        #expect(FileManager.default.names(in: store.root).count == 1)

        harness.uploader.discard(batch)

        #expect(FileManager.default.names(in: store.root).isEmpty, "a cancelled share leaves no copy behind")
    }

    @Test("Signing out also deletes the files kept for the app")
    func cancelDiscardsDeferredFiles() throws {
        let (store, files) = try makeStore()
        defer { try? FileManager.default.removeItem(at: files.root) }
        let harness = try Harness(deferredUploads: store)
        defer { harness.tearDown() }
        _ = try store.stageAndCommit(
            copying: files.source, fileName: Value.bigName, accountID: Harness.credentials.accountID, destination: ""
        )

        harness.uploader.cancel(keepingAccounts: [])

        #expect(store.isEmpty)
    }

    private static let overlappingRounds = 2000

    @Test("Two refusals learned together keep the lower limit")
    func refusalsLearnedTogetherKeepTheLowerLimit() {
        let server = Harness.credentials.serverBaseURL
        let sizes = [60, 40].map { Int64($0 * UploadSettings.bytesPerMiB) }
        let wrongRounds = (0 ..< Self.overlappingRounds).filter { _ in
            let defaults = InMemoryDefaults()
            DispatchQueue.concurrentPerform(iterations: sizes.count) { index in
                DeferredUploads.learnRefusal(ofBytes: sizes[index], serverURL: server, defaults: defaults)
            }
            return DeferredUploads.directLimitBytes(for: server, defaults: defaults) != sizes[1] / 2
        }

        #expect(wrongRounds.isEmpty)
    }

    @Test("A refused size lowers the limit for that server only, never below the proxy floor")
    func learnedLimit() throws {
        let defaults = InMemoryDefaults()
        let server = Harness.credentials.serverBaseURL
        let other = try #require(URL(string: TestHost.otherServerURLString))
        let mebibyte = Int64(UploadSettings.bytesPerMiB)

        #expect(DeferredUploads.directLimitBytes(for: server, defaults: defaults) == DeferredUploads.thresholdBytes)

        DeferredUploads.learnRefusal(ofBytes: 60 * mebibyte, serverURL: server, defaults: defaults)
        #expect(DeferredUploads.directLimitBytes(for: server, defaults: defaults) == 30 * mebibyte)
        #expect(DeferredUploads.directLimitBytes(for: other, defaults: defaults) == DeferredUploads.thresholdBytes)

        DeferredUploads.learnRefusal(ofBytes: 80 * mebibyte, serverURL: server, defaults: defaults)
        #expect(DeferredUploads.directLimitBytes(for: server, defaults: defaults) == 30 * mebibyte, "never raised")

        DeferredUploads.learnRefusal(ofBytes: 16 * mebibyte, serverURL: server, defaults: defaults)
        #expect(DeferredUploads.directLimitBytes(for: server, defaults: defaults) == Int64(UploadMode.largeFileBytes))

        let small = try #require(URL(string: "https://small.example.com"))
        DeferredUploads.learnRefusal(ofBytes: mebibyte, serverURL: small, defaults: defaults)
        #expect(
            DeferredUploads.directLimitBytes(for: small, defaults: defaults) == DeferredUploads.thresholdBytes,
            "a small file refused is not a size limit"
        )
    }

    @Test("A file a proxy refused as too large lowers the limit, so sharing it again keeps it for the app")
    func refusalIsLearnedFromTheBatch() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        let envelope = batch.directory.appendingPathComponent(batch.manifest.envelopes[0])
        let size = 40 * UploadSettings.bytesPerMiB
        let handle = try FileHandle(forWritingTo: envelope)
        try handle.truncate(atOffset: UInt64(size))
        try handle.close()

        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.tooLarge))

        let limit = DeferredUploads.directLimitBytes(for: batch.manifest.serverURL, defaults: harness.defaults)
        #expect(limit == Int64(size / 2))
    }
}
