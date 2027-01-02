import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSettings
@testable import FilesShared
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabOfflineTabTests: MainTabTestSupport {
    @Test(
        "A download requested from either screen is queued app wide and fetched through the client",
        arguments: [
            Source(
                name: TestValue.fromBrowse,
                action: .browse(.delegate(.tab(.downloadRequested([MainTabOfflineTabTests.movie]))))
            ),
            Source(
                name: TestValue.fromFavorites,
                action: .favorites(.delegate(.tab(.downloadRequested([MainTabOfflineTabTests.movie]))))
            ),
            Source(
                name: "from a folder opened in Offline",
                action: .downloads(.delegate(.tab(.downloadRequested([MainTabOfflineTabTests.movie]))))
            ),
            Source(
                name: "from a file shared with me",
                action: .shared(.delegate(.downloadRequested([MainTabOfflineTabTests.movie])))
            ),
            Source(
                name: "from inside a folder shared with me",
                action: .sharedBrowse(.delegate(.tab(.downloadRequested([MainTabOfflineTabTests.movie]))))
            ),
        ]
    )
    func downloadRequestedEnqueuesIntoTheAppWideDownloadQueue(_ source: Source) async throws {
        let requested = LockIsolated<[String]>([])
        let started = AsyncGate()
        let store = makeStore {
            $0.filesClient.flushDownloadConnections = {}
            $0.filesClient.downloadItem = { _, item, _ in
                requested.withValue { $0.append(item.id) }
                started.open()
                try await suspendUntilCancelled()
                throw CancellationError()
            }
        }

        await store.send(source.action)
        await store.receive(\.downloadQueue.enqueue) {
            $0.downloadQueue.jobs = [DownloadQueueFeature.DownloadJob(id: UUID(0), item: Self.movie, status: .queued)]
        }
        await store.receive(\.downloadQueue.startNextIfIdle) {
            $0.downloadQueue.jobs[id: UUID(0)]?.status = .running
            $0.downloadQueue.jobs[id: UUID(0)]?.startedAt = MockDate.date
        }
        await store.receive(\.transfers.queueActivityChanged)
        try await started.wait()
        await store.send(.downloadQueue(.cancelAllButtonTapped)) {
            $0.downloadQueue.jobs = []
        }
        await store.receive(\.downloadQueue.delegate.queueEmptied)
        await store.receive(\.transfers.queueActivityChanged)
        await store.receive(\.transfers.queueEmptied)
        await store.finish()
        #expect(requested.value == [TestPath.filesMovie])
    }

    private nonisolated static let movie = FileItem(
        name: TestFile.movie,
        path: TestFolder.files,
        dateModified: MockDate.date,
        size: 1,
        kind: TestKind.mkv
    )

    #if os(macOS)
        @Test("A drained queue shows the saved toast and Open takes the user to Downloads")
        func downloadQueueFinishedShowsTheSavedToastAndOpenGoesToDownloads() async {
            let store = makeStore { $0.localDownloadStore.list = { _ in [] } }

            await store.send(.downloadQueue(.delegate(.queueFinished(.init(savedCount: 3, failedCount: 0)))))
            await store.receive(\.transfers.downloadsFinished) {
                $0.transfers.downloadToast = L10n.DownloadQueue.savedMany(3)
            }
            await store.send(.transfers(.openDownloadsTab)) {
                $0.transfers.downloadToast = nil
            }
            await store.receive(\.transfers.delegate.showDownloads) { $0.selectedTab = .downloads }
            await store.receive(\.downloads.refreshButtonTapped) {
                $0.downloads.phase = .loading
            }
            await store.receive(\.downloads.downloadsResponse.success) {
                $0.downloads.phase = .loaded
            }
            await store.receive(\.downloads.delegate)
            await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
            await store.receive(\.offlineManage.usagesLoaded)
        }

        @Test("A single saved file gets the singular toast")
        func aSingleSavedFileGetsTheSingularToast() async {
            let store = makeStore()

            await store.send(.downloadQueue(.delegate(.queueFinished(.init(savedCount: 1, failedCount: 0)))))
            await store.receive(\.transfers.downloadsFinished) {
                $0.transfers.downloadToast = L10n.DownloadQueue.savedOne
            }
            await store.send(.transfers(.downloadToastDismissed)) {
                $0.transfers.downloadToast = nil
            }
        }
    #endif

    @Test("A drained queue with a failure shows no toast, the failed bar owns it")
    func downloadQueueFinishedWithFailuresShowsNoToast() async {
        let store = makeStore()

        await store.send(.downloadQueue(.delegate(.queueFinished(.init(savedCount: 1, failedCount: 1)))))
        await store.receive(\.transfers.downloadsFinished)
        #if os(iOS)
            await store.receive(\.transfers.deviceExport.queueFinished)
        #endif
    }

    @Test("A saved download refreshes the Downloads tab and the offline badges on both browse screens")
    func aSavedDownloadRefreshesTheDownloadsTabAndOfflineBadges() async {
        let store = makeStore { $0.localDownloadStore.list = { _ in [] } }

        await store.send(.downloadQueue(.delegate(.itemSaved)))
        await store.receive(\.downloads.refreshButtonTapped) {
            $0.downloads.phase = .loading
        }
        await store.receive(\.browse.offlineAvailabilityChanged)
        await store.receive(\.sharedBrowse.offlineAvailabilityChanged)
        await store.receive(\.favorites.stack.offlineAvailabilityRequested)
        await store.receive(\.favorites.offlineAvailabilityChanged)
        await store.receive(\.downloads.stack.offlineAvailabilityRequested)
        await store.receive(\.browse.root.offlineAvailabilityRequested)
        await store.receive(\.browse.root.offline.availabilityRequested)
        await store.receive(\.downloads.downloadsResponse.success) {
            $0.downloads.phase = .loaded
        }
        await store.receive(\.downloads.delegate)
        await store.receive(\.offlineManage.onAppear) { $0.offlineManage.phase = .loaded }
        await store.receive(\.offlineManage.usagesLoaded)
    }
}
