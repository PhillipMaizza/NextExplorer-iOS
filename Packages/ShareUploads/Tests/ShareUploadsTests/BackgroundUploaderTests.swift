import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils

@Suite("Background uploader lifecycle")
struct BackgroundUploaderTests {
    // MARK: Cancelling

    @Test("A cancelled batch reports nothing when its cancelled tasks call back")
    func cancelledBatchStaysQuiet() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()

        harness.uploader.cancel(keepingAccounts: [])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.other))
        harness.uploader.complete(batchID: batch.id, index: 1, result: .failure(.other))

        #expect(harness.recorder.outcomes.isEmpty, "no 'some files didn't upload' for an account that signed out")
        #expect(!harness.exists(batch.directory))
        #expect(harness.uploader.accountsNeedingSignIn().isEmpty)
    }

    @Test("Cancelling clears the sign in flags of accounts that left and keeps the others")
    func cancelClearsFlags() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let leaving = try harness.makeBatch(names: [TestFile.aPhoto], accountID: ShareUploadsTestValue.leavingAccount)
        let staying = try harness.makeBatch(names: [TestFile.aPhoto], accountID: ShareUploadsTestValue.stayingAccount)
        harness.uploader.complete(batchID: leaving.id, index: 0, result: .failure(.unauthorized))
        harness.uploader.complete(batchID: staying.id, index: 0, result: .failure(.unauthorized))
        #expect(harness.uploader.accountsNeedingSignIn() == [
            ShareUploadsTestValue.leavingAccount,
            ShareUploadsTestValue.stayingAccount,
        ])

        harness.uploader.cancel(keepingAccounts: [ShareUploadsTestValue.stayingAccount])

        #expect(harness.uploader.accountsNeedingSignIn() == [ShareUploadsTestValue.stayingAccount])
    }

    // MARK: Finishing

    @Test("A batch is reported once, with its uploaded count, when every file has a result")
    func finishesWhenComplete() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()

        harness.uploader.complete(batchID: batch.id, index: 0, result: .success)
        #expect(harness.recorder.outcomes.isEmpty)
        harness.uploader.complete(batchID: batch.id, index: 1, result: .success)

        let outcome = try #require(harness.recorder.outcomes.first)
        #expect(harness.recorder.outcomes.count == 1)
        #expect(outcome.uploaded == 2)
        #expect(outcome.failures.isEmpty)
        #expect(outcome.host == TestHost.server)
        #expect(outcome.destination == TestPath.photos2026)
        #expect(!harness.exists(batch.directory), "a fully uploaded batch leaves nothing behind")
    }

    @Test("A sent file's envelope is deleted, a failed one is kept for a retry")
    func failedEnvelopesAreKept() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()

        harness.uploader.complete(batchID: batch.id, index: 0, result: .success)
        harness.uploader.complete(batchID: batch.id, index: 1, result: .failure(.network))

        #expect(!harness.exists(batch.directory.appendingPathComponent(ShareUploadsTestValue.firstEnvelope)))
        #expect(harness.exists(batch.directory.appendingPathComponent(ShareUploadsTestValue.secondEnvelope)))
        let outcome = try #require(harness.recorder.outcomes.first)
        #expect(outcome.uploaded == 1)
        #expect(outcome.failures == [FailedUpload(name: TestFile.bPhoto, cause: .network)])
    }

    @Test("Finishing is claimed once even when many processes finish at the same time")
    func claimIsExclusive() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        Manifest.record(index: 0, result: .failure(.other), in: batch.directory)

        let uploader = harness.uploader
        DispatchQueue.concurrentPerform(iterations: 32) { _ in
            uploader.finishBatch(id: batch.id, manifest: batch.manifest)
        }

        #expect(harness.recorder.outcomes.count == 1)
        #expect(!Manifest.claim(batch.directory))
    }

    @Test("A duplicate result after the batch was reported does not report it again")
    func duplicateEventIsIgnored() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])

        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.network))
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.network))

        #expect(harness.recorder.outcomes.count == 1)
    }

    @Test("An out of range or unknown result is ignored")
    func unknownIndex() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])

        harness.uploader.complete(batchID: batch.id, index: 5, result: .success)
        harness.uploader.complete(batchID: TestID.uuid().uuidString, index: 0, result: .success)

        #expect(harness.recorder.outcomes.isEmpty)
        #expect(Manifest.results(in: batch.directory).isEmpty)
    }

    // MARK: Starting and retrying

    @Test("Starting a batch records its manifest and hands every file to the session with the cookie")
    func startSubmitsEveryFile() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let source = harness.root.appendingPathComponent(ShareUploadsTestValue.sourcePhoto)
        try Data("photo".utf8).write(to: source)
        var batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestFolder.photos)
        try batch.add(batch.envelope(for: source, fileName: ShareUploadsTestValue.firstPhoto))
        try batch.add(batch.envelope(for: source, fileName: Constants.secondPhoto))

        try harness.uploader.start(batch)

        let manifest = try #require(Manifest.load(from: harness.root.appendingPathComponent(batch.id)))
        #expect(manifest.fileNames == [ShareUploadsTestValue.firstPhoto, Constants.secondPhoto])
        #expect(manifest.startedAt == TestClock.reference)
        #expect(manifest.contentTypes.allSatisfy { $0.hasPrefix("multipart/form-data; boundary=") })
        let started = try #require(harness.starter.started.first)
        #expect(started.identifier == BackgroundUploader.identifierPrefix + batch.id)
        #expect(started.specs.map(\.index) == [0, 1])
        #expect(started.specs
            .allSatisfy {
                $0.request.value(forHTTPHeaderField: ShareUploadsTestValue.cookieHeader) == "connect.sid=secret"
            })
    }

    @Test("Retry resends only the failed files, with the current cookie, and the batch is reported again")
    func retryResendsFailed() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto, TestFile.bPhoto, TestFile.cPhoto])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .success)
        harness.uploader.complete(batchID: batch.id, index: 1, result: .failure(.unauthorized))
        harness.uploader.complete(batchID: batch.id, index: 2, result: .failure(.network))
        #expect(harness.recorder.outcomes.count == 1)
        #expect(harness.uploader.accountsNeedingSignIn() == [Harness.credentials.accountID])
        var fresh = Harness.credentials
        fresh.cookieValue = TestSession.refreshedCookieValue
        harness.clock.advance(by: 600)

        let count = harness.uploader.retryFailed(batchID: batch.id, credentials: fresh)

        #expect(count == 2)
        let started = try #require(harness.starter.started.first)
        #expect(started.specs.map(\.index) == [1, 2])
        #expect(started.specs
            .allSatisfy {
                $0.request.value(forHTTPHeaderField: ShareUploadsTestValue.cookieHeader) == "connect.sid=fresh"
            })
        #expect(harness.uploader.accountsNeedingSignIn().isEmpty, "signing in again settles the flag")
        let manifest = try #require(Manifest.load(from: batch.directory))
        #expect(manifest.startedAt == TestClock.reference.addingTimeInterval(600))

        harness.uploader.complete(batchID: batch.id, index: 1, result: .success)
        harness.uploader.complete(batchID: batch.id, index: 2, result: .success)

        #expect(harness.recorder.outcomes.count == 2)
        #expect(harness.recorder.outcomes.last?.uploaded == 3)
        #expect(!harness.exists(batch.directory), "everything went through, nothing is kept")
    }

    @Test("Retry refuses another account's batch, an unknown batch and a path that is no batch id")
    func retryGuards() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.other))
        var other = Harness.credentials
        other.username = TestUser.someoneElse

        #expect(harness.uploader.retryFailed(batchID: batch.id, credentials: other) == 0)
        #expect(harness.uploader.retryFailed(batchID: TestID.uuid().uuidString, credentials: Harness.credentials) == 0)
        #expect(harness.uploader.retryFailed(batchID: "../etc", credentials: Harness.credentials) == 0)
        #expect(harness.starter.started.isEmpty)
    }

    @Test("Retry has nothing to send when no failed envelope is left")
    func retryNeedsEnvelopes() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.other))
        try FileManager.default
            .removeItem(at: batch.directory.appendingPathComponent(ShareUploadsTestValue.firstEnvelope))

        #expect(harness.uploader.retryFailed(batchID: batch.id, credentials: Harness.credentials) == 0)
    }

    @Test(
        "A reported batch with failures keeps its envelopes until the retention ends, whatever the user does with the notification"
    )
    func failedEnvelopesSurviveUntilRetention() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.network))
        let marker = batch.directory.appendingPathComponent(ShareUploadsTestValue.finishedMarker)
        try FileManager.default.setAttributes([.modificationDate: TestClock.reference], ofItemAtPath: marker.path)

        harness.uploader.reconnectPending()
        #expect(harness.exists(batch.directory.appendingPathComponent(ShareUploadsTestValue.firstEnvelope)))
        harness.clock.advance(by: BackgroundUploader.failedRetention - 1)
        harness.uploader.reconnectPending()
        #expect(harness.exists(batch.directory.appendingPathComponent(ShareUploadsTestValue.firstEnvelope)))
        harness.clock.advance(by: 2)
        harness.uploader.reconnectPending()
        #expect(!harness.exists(batch.directory))
    }

    // MARK: Sign in flags

    @Test("Only a 401 flags the account as needing to sign in")
    func unauthorizedFlagsTheAccount() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto, TestFile.bPhoto, TestFile.cPhoto])

        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.forbidden))
        harness.uploader.complete(batchID: batch.id, index: 1, result: .failure(.network))
        #expect(harness.uploader.accountsNeedingSignIn().isEmpty)
        harness.uploader.complete(batchID: batch.id, index: 2, result: .failure(.unauthorized))

        #expect(harness.uploader.accountsNeedingSignIn() == [Harness.credentials.accountID])
        harness.uploader.clearNeedsSignIn(accountID: Harness.credentials.accountID)
        #expect(harness.uploader.accountsNeedingSignIn().isEmpty)
    }

    // MARK: Disk space

    @Test("A file that does not fit is refused with the specific error and leaves no envelope")
    func insufficientSpace() throws {
        let harness = try Harness(availableCapacity: { _ in 1024 })
        defer { harness.tearDown() }
        let source = harness.root.appendingPathComponent(Constants.bigFile)
        try Data(count: 2048).write(to: source)
        let batch = try harness.uploader.makeBatch(credentials: Harness.credentials, destination: TestFolder.docs)

        #expect(throws: ShareUploadError.insufficientSpace) {
            try batch.envelope(for: source, fileName: Constants.bigFile)
        }
        let leftovers = try FileManager.default
            .contentsOfDirectory(atPath: harness.root.appendingPathComponent(batch.id).path)
        #expect(leftovers.isEmpty)
    }

    @Test("Room is judged against the file size plus a reserve")
    func roomDecision() {
        #expect(DiskSpace.hasRoom(forBytes: 100, available: nil), "an unknown capacity never blocks")
        #expect(DiskSpace.hasRoom(forBytes: 100, available: 100 + DiskSpace.reservedBytes))
        #expect(!DiskSpace.hasRoom(forBytes: 100, available: 100 + DiskSpace.reservedBytes - 1))
        #expect(!DiskSpace.hasRoom(forBytes: 0, available: 0))
    }
}

private enum Constants {
    static let bigFile = "big.bin"
    static let secondPhoto = "two.jpg"
}
