import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

extension UploadsFailureAndResumeTests {
    @Test
    func appResumedRestartsAnUploadThatWedgedWellPastAPlausibleTransferTime() async {
        let wedgedAt = now.addingTimeInterval(-600)
        let store = makeStore(
            state([job(TestFile.aText, 0, .running, startedAt: wedgedAt), job(TestFile.bText, 1, .queued)]),
            upload: { _, _ in
                try await suspendUntilCancelled()
                throw CancellationError()
            }
        )

        await store.send(.appResumed)
        await store.receive(\.stillnessGraceEnded) {
            $0.jobs[id: UUID(0)]?.status = .queued
            $0.jobs[id: UUID(0)]?.autoRetryCount = 1
        }
        await store.receive(\.startNextIfIdle) { markUploading(&$0, 0) }
        await store.send(.cancelAllButtonTapped) { $0.jobs = [] }
        await store.receive(\.delegate.queueEmptied)
        await store.finish()
    }

    @Test("A long upload that is still moving goes on when the app comes back")
    func aLongUploadThatMovesIsLeftAlone() async {
        let store = makeStore(state([job(TestFile.aText, 0, .running, startedAt: now.addingTimeInterval(-600))]))

        await store.send(.progress(id: UUID(0), 0.5)) {
            $0.jobs[id: UUID(0)]?.progress = 0.5
            $0.jobs[id: UUID(0)]?.fractionPerSecond = 0.5 / 600
            $0.jobs[id: UUID(0)]?.lastProgressAt = now
        }
        await store.send(.appResumed)
        await store.finish()
        #expect(store.state.jobs[id: UUID(0)]?.status == .running)
    }

    @Test("An upload that stood still while the app was suspended goes on when it moves again in time")
    func anUploadThatMovesAgainAfterSuspensionIsLeftAlone() async {
        let clock = TestClock()
        let store = makeStore(
            state([job(TestFile.aText, 0, .running, startedAt: now.addingTimeInterval(-600))]), clock: clock
        )

        await store.send(.appResumed)
        await clock.advance(by: .seconds(29))
        await store.send(.progress(id: UUID(0), 0.5)) {
            $0.jobs[id: UUID(0)]?.progress = 0.5
            $0.jobs[id: UUID(0)]?.fractionPerSecond = 0.5 / 600
            $0.jobs[id: UUID(0)]?.lastProgressAt = now
        }
        await clock.advance(by: .seconds(1))
        await store.receive(\.stillnessGraceEnded)
        await store.finish()
        #expect(store.state.jobs[id: UUID(0)]?.status == .running)
    }

    @Test
    func anUploadJustUnderTheWedgeAgeIsLeftAlone() async {
        let store = makeStore(state([job(TestFile.aText, 0, .running, startedAt: now.addingTimeInterval(-299))]))

        await store.send(.appResumed)
        await store.finish()
        #expect(sweeps.value == 1)
    }

    @Test("An upload that stops after its last byte waits for the user, because the server may have the file")
    func aFullySentUploadIsNotSentAgain() async {
        var sent = job(TestFile.aText, 0, .running, startedAt: now.addingTimeInterval(-600))
        sent.progress = 1
        let store = makeStore(state([sent]))

        await store.send(.appResumed)
        await store.receive(\.stillnessGraceEnded) { markFailed(&$0, 0, L10n.Uploads.failedGeneric) }
        await store.receive(\.delegate.queueFinished)
        await store.finish()
        #expect(uploadCalls.value.isEmpty)
    }

    @Test
    func aWedgedUploadAtTheRetryCapFailsAndAnnouncesTheDrainedQueue() async {
        let store = makeStore(state([job(
            TestFile.aText,
            0,
            .running,
            autoRetryCount: 3,
            startedAt: now.addingTimeInterval(-600)
        )]))

        await store.send(.appResumed)
        await store.receive(\.stillnessGraceEnded) { markFailed(&$0, 0, L10n.Uploads.failedGeneric) }
        await store.receive(.delegate(.queueFinished(summary(
            uploaded: 0,
            failed: 1,
            lastDestination: nil,
            changedPaths: []
        ))))
        await store.finish()
        #expect(store.state.jobs[id: UUID(0)]?.autoRetryCount == 3)
    }

    @Test("A slow upload of a huge file still counts as moving between two percent steps")
    func aSlowUploadStillReportsThatItMoves() async {
        let start = now
        let today = LockIsolated(start)
        let later = start.addingTimeInterval(30)
        let store = makeStore(state([job(TestFile.aText, 0, .queued)]), upload: { _, progress in
            progress(0.001)
            today.setValue(later)
            progress(0.002)
            progress(0.003)
        })
        store.dependencies.date = DateGenerator { today.value }

        await store.send(.startNextIfIdle) { markUploading(&$0, 0) }
        await store.receive(.progress(id: UUID(0), 0.002)) {
            $0.jobs[id: UUID(0)]?.progress = 0.002
            $0.jobs[id: UUID(0)]?.fractionPerSecond = 0.002 / 30
            $0.jobs[id: UUID(0)]?.lastProgressAt = later
        }
        await store.receive(\.uploadResponse) { markCompleted(&$0, 0) }
        await store.receive(\.delegate)
        await store.finish()
    }
}
