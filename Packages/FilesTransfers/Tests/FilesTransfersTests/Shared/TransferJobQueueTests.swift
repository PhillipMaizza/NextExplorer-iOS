import ComposableArchitecture
import CoreModels
import FilesSupport
@testable import FilesTransfers
import Foundation
import Testing
import TestUtils

@Suite("Download and upload queues share one set of job operations")
struct TransferJobQueueTests {
    struct Fixture<Queue: TransferJobQueue> {
        let empty: Queue
        let job: (Int, TransferJobStatus) -> Queue.Job

        func queue(_ statuses: [TransferJobStatus]) -> Queue {
            var queue = empty
            queue.jobs = IdentifiedArray(uniqueElements: statuses.enumerated().map { job($0.offset, $0.element) })
            return queue
        }
    }

    static var downloads: Fixture<DownloadQueueFeature.State> {
        Fixture(empty: DownloadQueueFeature.State(serverURL: URL(fileURLWithPath: "/"))) { index, status in
            let item = FileItem(
                name: "f\(index).txt", path: TestFolder.docs, dateModified: MockDate.date, size: 1, kind: TestKind.text
            )
            return DownloadQueueFeature.DownloadJob(id: UUID(index), item: item, status: status)
        }
    }

    static var uploads: Fixture<UploadsFeature.State> {
        Fixture(empty: UploadsFeature.State(serverURL: URL(fileURLWithPath: "/"))) { index, status in
            UploadsFeature.UploadJob(
                upload: PendingUpload(
                    id: UUID(index),
                    fileURL: URL(fileURLWithPath: "/staging/f\(index)"),
                    fileName: "f\(index)",
                    destination: TestFolder.inbox
                ),
                progress: 0,
                status: status
            )
        }
    }

    @Test func enqueueDropsFinishedRowsOnlyWhileIdle() {
        func check(_ fixture: Fixture<some TransferJobQueue>) {
            var idle = fixture.queue([.completed, .failed("x")])
            let result1 = idle.enqueue([fixture.job(9, .queued)])
            #expect(result1)
            #expect(idle.jobs.map(\.status) == [.queued])

            var interrupted = fixture.queue([.interrupted("x"), .completed])
            let result4 = interrupted.enqueue([fixture.job(9, .queued)])
            #expect(result4)
            #expect(interrupted.jobs.map(\.status) == [.interrupted("x"), .queued])

            var busy = fixture.queue([.completed, .running])
            let result2 = busy.enqueue([fixture.job(9, .queued)])
            #expect(result2)
            #expect(busy.jobs.map(\.status) == [.completed, .running, .queued])

            var none = fixture.queue([.completed])
            let result3 = none.enqueue([])
            #expect(!result3)
            #expect(none.jobs.map(\.status) == [.completed])
        }
        check(Self.downloads)
        check(Self.uploads)
    }

    @Test func startNextOnlyWhenNothingRuns() {
        func check(_ fixture: Fixture<some TransferJobQueue>) {
            var busy = fixture.queue([.running, .queued])
            let started1 = busy.startNextQueued()?.id
            #expect(started1 == nil)
            var idle = fixture.queue([.completed, .queued, .queued])
            let started2 = idle.startNextQueued()?.id
            #expect(started2 == UUID(1))
            #expect(idle.jobs.map(\.status) == [.completed, .running, .queued])
        }
        check(Self.downloads)
        check(Self.uploads)
    }

    @Test func cancellingTheLastPendingJobAnnouncesTheDrainOnlyAfterSomethingLanded() {
        func check(_ fixture: Fixture<some TransferJobQueue>) {
            var landed = fixture.queue([.completed, .running])
            let result1 = landed.removeJob(id: UUID(1))
            #expect(result1)
            var nothingLanded = fixture.queue([.failed("x"), .running])
            let result2 = nothingLanded.removeJob(id: UUID(1))
            #expect(!result2)
            var stillPending = fixture.queue([.completed, .running, .queued])
            let result3 = stillPending.removeJob(id: UUID(1))
            #expect(!result3)
            var finished = fixture.queue([.completed, .failed("x")])
            let result4 = finished.removeJob(id: UUID(0))
            #expect(!result4)
            #expect(finished.jobs.map(\.status) == [.failed("x")])
        }
        check(Self.downloads)
        check(Self.uploads)
    }

    @Test func retryRequeuesOnlyFailedJobs() {
        func check(_ fixture: Fixture<some TransferJobQueue>) {
            var one = fixture.queue([.failed("x"), .failed("y"), .completed])
            let result1 = one.requeueFailed(id: UUID(1)) { _ in }
            #expect(result1)
            #expect(one.jobs.map(\.status) == [.failed("x"), .queued, .completed])
            let result2 = one.requeueFailed(id: UUID(2)) { _ in }
            #expect(!result2)

            var tooLarge = fixture.queue([.rejected("z")])
            let resent = tooLarge.requeueFailed { _ in }
            #expect(!resent)
            #expect(!tooLarge.canRetryFailed)
            #expect(tooLarge.failedCount == 1)

            var all = fixture.queue([.failed("x"), .interrupted("y"), .completed])
            let result3 = all.requeueFailed { _ in }
            #expect(result3)
            #expect(all.jobs.map(\.status) == [.queued, .queued, .completed])
            let result4 = all.requeueFailed { _ in }
            #expect(!result4)
        }
        check(Self.downloads)
        check(Self.uploads)
    }

    @Test func clearingRemovesWhatTheFilterMatches() {
        func check(_ fixture: Fixture<some TransferJobQueue>) {
            var queue = fixture.queue([.completed, .failed("x"), .queued])
            queue.removeJobs { $0 == .completed }
            #expect(queue.jobs.map(\.status) == [.failed("x"), .queued])
            queue.removeJobs { $0.isTerminal }
            #expect(queue.jobs.map(\.status) == [.queued])
        }
        check(Self.downloads)
        check(Self.uploads)
    }
}
