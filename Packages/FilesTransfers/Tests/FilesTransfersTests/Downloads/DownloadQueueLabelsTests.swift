import ComposableArchitecture
import CoreModels
import FilesSettings
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@MainActor
struct DownloadQueueLabelsTests {
    typealias Job = DownloadQueueFeature.DownloadJob

    private let locale = Locale(identifier: "en_US")
    private let item = FileItem(
        name: TestFile.aPDF, path: TestFolder.files, dateModified: MockDate.date, size: 2_000_000, kind: TestKind.pdf
    )

    private func job(_ status: TransferJobStatus, received: Int64 = 0, id: Int = 0) -> Job {
        var job = Job(id: UUID(id), item: item, status: status)
        job.receivedBytes = received
        return job
    }

    private func state(_ jobs: [Job]) -> DownloadQueueFeature.State {
        var state = DownloadQueueFeature.State(serverURL: URL(fileURLWithPath: "/"))
        state.jobs = IdentifiedArray(uniqueElements: jobs)
        return state
    }

    @Test("A saved label is the bare status until bytes arrived, then adds the size")
    func savedLabelAddsBytes() {
        #expect(DownloadQueueFeature.State.savedLabel(job(.completed), locale: locale) == L10n.DownloadQueue
            .statusSaved)
        let label = DownloadQueueFeature.State.savedLabel(job(.completed, received: 2_000_000), locale: locale)
        #expect(label.hasPrefix(L10n.DownloadQueue.statusSaved))
        #expect(label.hasSuffix(DownloadProgressText.bytes(2_000_000, locale: locale)))
    }

    @Test("Rows keep the job order and carry the item size as the subtitle")
    func rowsFollowJobs() {
        let first = Job(id: UUID(1), item: item, status: .queued)
        let second = Job(id: UUID(2), item: item, status: .completed)
        let rows = state([first, second]).queueRows(locale: locale)
        #expect(rows.map(\.id) == [UUID(1), UUID(2)])
        #expect(rows.map(\.subtitle) == Array(
            repeating: DownloadProgressText.bytes(2_000_000, locale: locale),
            count: 2
        ))
    }

    @Test("The summary counts saved of all and flags failures only when there are some")
    func summaryCounts() {
        let clean = state([job(.completed, id: 1), job(.queued, id: 2)]).queueSummary(locale: locale)
        #expect(clean.done == L10n.DownloadQueue.summary(1, 2))
        #expect(clean.failure == nil)
        let failing = state([job(.failed("x"), id: 1), job(.completed, id: 2)]).queueSummary(locale: locale)
        #expect(failing.failure == TransferFailureText.downloads(1))
    }

    @Test("The queue total adds up bytes over every job and stays empty until a size is known")
    func queueTotalSumsBytes() {
        #expect(state([]).queueTotal(locale: locale) == nil)
        let total = state([job(.completed, id: 1), job(.queued, id: 2)]).queueTotal(locale: locale)
        #expect(total == TransferQueueTotal(
            text: L10n.DownloadQueue.bytesOf("2.0", DownloadProgressText.bytes(4_000_000, locale: locale)),
            fraction: 0.5
        ))
    }

    @Test("Nothing received yet reads as a number, never as a spelled out zero")
    func zeroBytesIsANumber() {
        #expect(DownloadProgressText.bytes(0, locale: MockDate.english) == "0 bytes")
    }
}
