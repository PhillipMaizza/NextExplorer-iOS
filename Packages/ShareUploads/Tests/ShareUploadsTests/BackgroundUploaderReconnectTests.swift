import CoreModels
import Foundation
@testable import ShareUploads
import Testing
import TestUtils
import UserNotifications

@Suite("Background uploader reconnecting")
struct BackgroundUploaderReconnectTests {
    // MARK: Reconnecting

    @Test("Reconnecting reports a batch that ended while nobody listened, once, however often it runs")
    func reconnectIsIdempotent() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()
        Manifest.record(index: 0, result: .success, in: batch.directory)
        Manifest.record(index: 1, result: .failure(.serverFull), in: batch.directory)

        harness.uploader.reconnectPending()
        let marker = batch.directory.appendingPathComponent(ShareUploadsTestValue.finishedMarker)
        try FileManager.default.setAttributes([.modificationDate: TestClock.reference], ofItemAtPath: marker.path)
        harness.uploader.reconnectPending()
        harness.uploader.reconnectPending()

        let outcome = try #require(harness.recorder.outcomes.first)
        #expect(harness.recorder.outcomes.count == 1)
        #expect(outcome.failures == [FailedUpload(name: TestFile.bPhoto, cause: .serverFull)])
        #expect(harness.exists(batch.directory), "a reported batch with failures waits for a retry")
    }

    @Test("Two reconnects with no live task submit each unsent file once")
    func reconnectNeverSubmitsAnIndexTwice() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()

        harness.uploader.reconnect(batchID: batch.id, manifest: batch.manifest, credentials: Harness.credentials)
        harness.uploader.reconnect(batchID: batch.id, manifest: batch.manifest, credentials: Harness.credentials)

        #expect(harness.starter.started.map { $0.specs.map(\.index) } == [[0, 1]])
    }

    @Test("A fully uploaded batch found at reconnect is reported and removed")
    func reconnectCleansFinishedBatch() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()
        Manifest.record(index: 0, result: .success, in: batch.directory)
        Manifest.record(index: 1, result: .success, in: batch.directory)

        harness.uploader.reconnectPending()

        #expect(harness.recorder.outcomes.first?.uploaded == 2)
        #expect(!harness.exists(batch.directory))
    }

    @Test("The pending action depends on age, results and the finished marker")
    func pendingActions() {
        let start = TestClock.reference
        func action(results: Int, claimedAt: Date? = nil, after: TimeInterval) -> BackgroundUploader.PendingAction {
            BackgroundUploader.pendingAction(
                startedAt: start, resultCount: results, fileCount: 2, claimedAt: claimedAt,
                now: start.addingTimeInterval(after)
            )
        }
        #expect(action(results: 0, after: BackgroundUploader.youngAge - 1) == .wait, "the extension may still own it")
        #expect(action(results: 0, after: BackgroundUploader.youngAge + 1) == .reconnect)
        #expect(action(results: 2, after: 1) == .finish, "everything reported already, whoever owns it")
        #expect(action(results: 1, after: BackgroundUploader.youngAge + 1) == .reconnect)
        #expect(action(results: 2, claimedAt: start, after: 10) == .wait)
        #expect(action(results: 2, claimedAt: start, after: BackgroundUploader.failedRetention + 1) == .expire)
    }

    @Test("A young started batch is left alone at reconnect, an old one without results is not finished early")
    func youngBatchIsSkipped() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()
        harness.clock.advance(by: BackgroundUploader.youngAge - 1)

        harness.uploader.reconnectPending()

        #expect(harness.recorder.outcomes.isEmpty)
        #expect(harness.exists(batch.directory))
    }

    @Test("A reported batch past its retention is deleted at reconnect")
    func retentionExpires() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto])
        harness.uploader.complete(batchID: batch.id, index: 0, result: .failure(.network))
        let marker = batch.directory.appendingPathComponent(ShareUploadsTestValue.finishedMarker)
        try FileManager.default.setAttributes([.modificationDate: TestClock.reference], ofItemAtPath: marker.path)

        harness.clock.advance(by: BackgroundUploader.failedRetention - 60)
        #expect(harness.uploader.reconnectPending() == 0)
        #expect(harness.exists(batch.directory))

        harness.clock.advance(by: 120)
        #expect(harness.uploader.reconnectPending() == 1)
        #expect(!harness.exists(batch.directory))
        #expect(harness.recorder.outcomes.count == 1, "expiring never reports again")
    }

    @Test("Lost files count as unseen while notifications are off or were never allowed", arguments: [
        (UNAuthorizationStatus.denied, 2, 2),
        (.notDetermined, 2, 2),
        (.denied, 0, 0),
        (.authorized, 2, 0),
        (.provisional, 2, 0),
    ])
    func unseenLostFiles(status: UNAuthorizationStatus, lost: Int, expected: Int) async {
        let authorization = NotificationAuthorization(status: { status }, request: { _ in false })

        #expect(await UploadNotifier.unseen(lost, using: authorization) == expected)
    }

    @Test("A batch no task runs for is abandoned only once it is older than the stale age")
    func abandonedDecision() {
        let start = TestClock.reference
        #expect(BackgroundUploader.isAbandoned(
            liveTaskCount: 0,
            startedAt: start,
            now: start.addingTimeInterval(BackgroundUploader.staleAge + 1)
        ))
        #expect(!BackgroundUploader.isAbandoned(
            liveTaskCount: 0,
            startedAt: start,
            now: start.addingTimeInterval(BackgroundUploader.staleAge - 1)
        ))
        #expect(!BackgroundUploader.isAbandoned(
            liveTaskCount: 2,
            startedAt: start,
            now: start.addingTimeInterval(BackgroundUploader.staleAge + 1)
        ))
    }

    @Test("Abandoning reports the files still outstanding as failed and keeps their envelopes")
    func abandonOutstanding() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch(names: [TestFile.aPhoto, TestFile.bPhoto, TestFile.cPhoto])
        Manifest.record(index: 0, result: .success, in: batch.directory)

        harness.uploader.abandonOutstanding(batchID: batch.id)
        harness.uploader.abandonOutstanding(batchID: batch.id)

        let outcome = try #require(harness.recorder.outcomes.first)
        #expect(harness.recorder.outcomes.count == 1)
        #expect(outcome.uploaded == 1)
        #expect(outcome.failures.map(\.name) == [TestFile.bPhoto, TestFile.cPhoto])
        #expect(outcome.failures.allSatisfy { $0.cause == .other })
        #expect(harness.exists(batch.directory.appendingPathComponent(ShareUploadsTestValue.secondEnvelope)))
    }

    @Test("An old batch staged but never started is cleaned up, a recent one is kept")
    func unstartedBatches() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        func unstarted() throws -> URL {
            let directory = harness.root.appendingPathComponent(TestID.uuid().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Data("half written".utf8).write(to: directory.appendingPathComponent(ShareUploadsTestValue.xEnvelope))
            return directory
        }
        let old = try unstarted()
        let recent = try unstarted()
        try FileManager.default.setAttributes(
            [.modificationDate: TestClock.reference.addingTimeInterval(-BackgroundUploader.staleAge - 60)],
            ofItemAtPath: old.path
        )
        try FileManager.default.setAttributes(
            [.modificationDate: TestClock.reference.addingTimeInterval(-60)], ofItemAtPath: recent.path
        )

        harness.uploader.reconnectPending()

        #expect(!harness.exists(old))
        #expect(harness.exists(recent))
    }

    @Test("A folder that cannot be read counts as stale")
    func missingFolderIsStale() {
        #expect(BackgroundUploader.isStale(
            URL(fileURLWithPath: "/nonexistent/\(TestID.uuid().uuidString)"),
            now: TestClock.reference
        ))
    }

    // MARK: Waking up

    @Test("The wake up completion is held only when there are events left to wait for")
    func eventsDecision() {
        #expect(BackgroundUploader.shouldCompleteEventsImmediately(
            liveTaskCount: 0,
            hasManifest: false,
            isClaimed: false
        ))
        #expect(BackgroundUploader.shouldCompleteEventsImmediately(
            liveTaskCount: 0,
            hasManifest: true,
            isClaimed: true
        ))
        #expect(!BackgroundUploader.shouldCompleteEventsImmediately(
            liveTaskCount: 0,
            hasManifest: true,
            isClaimed: false
        ))
        #expect(!BackgroundUploader.shouldCompleteEventsImmediately(
            liveTaskCount: 3,
            hasManifest: false,
            isClaimed: false
        ))
    }

    @Test("Waking up for a session with no batch calls the system completion once, at once, with no timer left")
    func unknownSessionCompletesAtOnce() async throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let identifier = BackgroundUploader.identifierPrefix + TestID.uuid().uuidString
        let fired = Counter()

        await withCheckedContinuation { continuation in
            harness.uploader.handleEvents(forSession: identifier) {
                fired.call()
                continuation.resume()
            }
        }

        #expect(fired.count == 1)
        #expect(harness.events.scheduledDelays == [BackgroundUploader.eventsTimeout], "the safety timer was armed")
        #expect(harness.events.pendingTimers == 0, "and cancelled once the completion had run")
    }

    @Test("Waking up for a batch with live tasks holds the completion until the safety timer or the events finish")
    func liveTasksHoldTheCompletion() throws {
        let harness = try Harness()
        defer { harness.tearDown() }
        let batch = try harness.makeBatch()
        harness.tasks.set(LiveTasks(count: 2, indexes: [0, 1]), forBatch: batch.id)
        let fired = Counter()

        harness.uploader.handleEvents(
            forSession: BackgroundUploader.identifierPrefix + batch.id,
            completion: fired.call
        )
        #expect(fired.count == 0)
        #expect(harness.events.pendingTimers == 1)

        harness.events.fireTimers()
        #expect(fired.count == 1, "the timer completes it before the system's deadline")
    }
}
