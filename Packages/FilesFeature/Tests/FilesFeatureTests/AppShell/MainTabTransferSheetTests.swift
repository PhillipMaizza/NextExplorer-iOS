import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabTransferSheetTests: MainTabTestSupport {
    struct Emptying: Sendable, CustomTestStringConvertible {
        let queue: TransferQueue
        let action: MainTabFeature.Action
        let testDescription: String
    }

    nonisolated static let emptying: [Emptying] = [
        Emptying(
            queue: .uploads,
            action: .uploads(.cancelJobTapped(id: UUID(0))),
            testDescription: "uploads cancel job"
        ),
        Emptying(queue: .uploads, action: .uploads(.cancelAllTapped), testDescription: "uploads cancel all"),
        Emptying(queue: .uploads, action: .uploads(.clearFinishedTapped), testDescription: "uploads clear finished"),
        Emptying(queue: .uploads, action: .uploads(.clearCompletedTapped), testDescription: "uploads clear completed"),
        Emptying(
            queue: .downloads,
            action: .downloadQueue(.cancelJobTapped(id: UUID(0))),
            testDescription: "downloads cancel job"
        ),
        Emptying(queue: .downloads, action: .downloadQueue(.cancelAllTapped), testDescription: "downloads cancel all"),
        Emptying(
            queue: .downloads,
            action: .downloadQueue(.clearFinishedTapped),
            testDescription: "downloads clear finished"
        ),
        Emptying(
            queue: .downloads,
            action: .downloadQueue(.clearCompletedTapped),
            testDescription: "downloads clear completed"
        ),
    ]

    private func stateWithOneCompletedJobInEachQueue(
        _ mutate: (inout MainTabFeature.State) -> Void = { _ in }
    ) -> MainTabFeature.State {
        makeState {
            $0.uploads.jobs = [UploadsFeature.UploadJob(
                id: UUID(0), fileURL: URL(fileURLWithPath: TestPath.tmpAText), fileName: TestFile.aText,
                destination: TestFolder.inbox, progress: 1, status: .completed
            )]
            $0.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(
                id: UUID(0),
                item: FileItem(
                    name: TestFile.aMKV,
                    path: TestFolder.files,
                    dateModified: MockDate.date,
                    size: 10,
                    kind: "mkv"
                ),
                status: .completed
            )]
            mutate(&$0)
        }
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func openingAQueueShowsItsPanel(queue: TransferQueue) async {
        let store = makeStore()

        await store.send(.transferSheetPresented(queue)) { $0.transferSheet = queue }
    }

    @Test
    func openingTheOtherQueueReplacesThePanel() async {
        let store = makeStore(makeState { $0.transferSheet = .uploads })

        await store.send(.transferSheetPresented(.downloads)) { $0.transferSheet = .downloads }
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func dismissingClosesThePanel(queue: TransferQueue) async {
        let store = makeStore(makeState { $0.transferSheet = queue })

        await store.send(.transferSheetPresented(nil)) { $0.transferSheet = nil }
    }

    private func makeQueueStore(_ state: MainTabFeature.State) -> TestStoreOf<MainTabFeature> {
        makeStore(state) {
            $0.uploadStaging.discard = { _ in }
            $0.deviceSaver.discard = { _ in }
        }
    }

    private func sendEmptying(
        _ emptying: Emptying,
        sheetBefore: TransferQueue,
        sheetAfter: TransferQueue?
    ) async {
        let store = makeQueueStore(stateWithOneCompletedJobInEachQueue { $0.transferSheet = sheetBefore })

        await store.send(emptying.action) {
            switch emptying.queue {
            case .uploads: $0.uploads.jobs = []
            case .downloads: $0.downloadQueue.jobs = []
            }
            $0.transferSheet = sheetAfter
        }
        if case .uploads(.cancelJobTapped) = emptying.action {
            await store.receive(\.uploads.startNextIfIdle)
        }
        if case .downloadQueue(.cancelJobTapped) = emptying.action {
            await store.receive(\.downloadQueue.startNextIfIdle)
        }
        switch emptying.queue {
        case .uploads: await store.receive(\.uploads.delegate.queueEmptied)
        case .downloads: await store.receive(\.downloadQueue.delegate.queueEmptied)
        }
    }

    @Test(arguments: emptying)
    func aQueueThatEmptiesOutClosesItsOwnPanel(case emptying: Emptying) async {
        await sendEmptying(emptying, sheetBefore: emptying.queue, sheetAfter: nil)
    }

    @Test(arguments: emptying)
    func aQueueThatEmptiesOutLeavesTheOtherQueuesPanelOpen(case emptying: Emptying) async {
        let other: TransferQueue = emptying.queue == .uploads ? .downloads : .uploads
        await sendEmptying(emptying, sheetBefore: other, sheetAfter: other)
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func clearingFinishedJobsWhileOneStillRunsKeepsThePanelOpen(queue: TransferQueue) async {
        let running = UploadsFeature.UploadJob(
            id: UUID(1), fileURL: URL(fileURLWithPath: TestPath.tmpBText), fileName: TestFile.bText,
            destination: TestFolder.inbox, progress: 0.5, status: .uploading
        )
        let downloading = DownloadQueueFeature.DownloadJob(
            id: UUID(1),
            item: FileItem(
                name: TestFile.bMKV,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 10,
                kind: "mkv"
            ),
            status: .downloading
        )
        let store = makeQueueStore(stateWithOneCompletedJobInEachQueue {
            $0.uploads.jobs.append(running)
            $0.downloadQueue.jobs.append(downloading)
            $0.transferSheet = queue
        })

        switch queue {
        case .uploads: await store.send(.uploads(.clearFinishedTapped)) { $0.uploads.jobs = [running] }
        case .downloads: await store
            .send(.downloadQueue(.clearFinishedTapped)) { $0.downloadQueue.jobs = [downloading] }
        }
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func cancellingOneOfTwoJobsKeepsThePanelOpen(queue: TransferQueue) async {
        let second = UploadsFeature.UploadJob(
            id: UUID(1), fileURL: URL(fileURLWithPath: TestPath.tmpBText), fileName: TestFile.bText,
            destination: TestFolder.inbox, progress: 0, status: .failed(TestAccount.rejectedPassword)
        )
        let secondDownload = DownloadQueueFeature.DownloadJob(
            id: UUID(1),
            item: FileItem(
                name: TestFile.bMKV,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 10,
                kind: "mkv"
            ),
            status: .failed(TestFailure.boom)
        )
        let store = makeQueueStore(stateWithOneCompletedJobInEachQueue {
            $0.uploads.jobs.append(second)
            $0.downloadQueue.jobs.append(secondDownload)
            $0.transferSheet = queue
        })

        switch queue {
        case .uploads:
            await store.send(.uploads(.cancelJobTapped(id: UUID(0)))) { $0.uploads.jobs = [second] }
            await store.receive(\.uploads.startNextIfIdle)
        case .downloads:
            await store.send(.downloadQueue(.cancelJobTapped(id: UUID(0)))) { $0.downloadQueue.jobs = [secondDownload] }
            await store.receive(\.downloadQueue.startNextIfIdle)
        }
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func clearingCompletedJobsKeepsFailedOnesAndThePanelOpen(queue: TransferQueue) async {
        let failed = UploadsFeature.UploadJob(
            id: UUID(1), fileURL: URL(fileURLWithPath: TestPath.tmpBText), fileName: TestFile.bText,
            destination: TestFolder.inbox, progress: 0, status: .failed(TestAccount.rejectedPassword)
        )
        let failedDownload = DownloadQueueFeature.DownloadJob(
            id: UUID(1),
            item: FileItem(
                name: TestFile.bMKV,
                path: TestFolder.files,
                dateModified: MockDate.date,
                size: 10,
                kind: "mkv"
            ),
            status: .failed(TestFailure.boom)
        )
        let store = makeQueueStore(stateWithOneCompletedJobInEachQueue {
            $0.uploads.jobs.append(failed)
            $0.downloadQueue.jobs.append(failedDownload)
            $0.transferSheet = queue
        })

        switch queue {
        case .uploads: await store.send(.uploads(.clearCompletedTapped)) { $0.uploads.jobs = [failed] }
        case .downloads: await store
            .send(.downloadQueue(.clearCompletedTapped)) { $0.downloadQueue.jobs = [failedDownload] }
        }
    }

    @Test
    func openingAnEmptyQueueStaysOpen() async {
        let store = makeStore()

        await store.send(.transferSheetPresented(.downloads)) { $0.transferSheet = .downloads }
        #expect(store.state.downloadQueue.jobs.isEmpty)
    }

    @Test(arguments: [TransferQueue.uploads, .downloads])
    func showingTheDownloadsTabClosesOnlyTheDownloadsPanel(open: TransferQueue) async {
        let store = makeStore(makeState { $0.transferSheet = open }) { $0.localDownloadStore.list = { _ in [] } }

        await store.send(.openDownloadsTab) {
            if open == .downloads {
                $0.transferSheet = nil
            }
            $0.selectedTab = .downloads
        }
        await store.receive(\.downloads.refreshButtonTapped) { $0.downloads.phase = .loading }
        await store.receive(\.downloads.downloadsResponse.success) { $0.downloads.phase = .loaded }
    }
}
