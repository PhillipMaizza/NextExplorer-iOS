import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

/// A sync that cannot fit on the device says so instead of filling the disk and failing file by file.
@Suite(.isolatedDependencies)
@MainActor
struct OfflineDownloadsSpaceTests: OfflineDownloadsTestSupport {
    private enum Constants {
        static let root = "A"
        static let fileSize: Int64 = 500
    }

    private func run(freeBytes: Int64, downloaded: LockIsolated<[String]>) -> Run {
        makeRun(
            offline: pinnedStore([Constants.root]),
            browse: { [self] path in
                listing([file(TestFile.aText, path: path, size: Constants.fileSize)], path: path)
            },
            download: { item in
                downloaded.withValue { $0.append(item.name) }
                return URL(fileURLWithPath: "/tmp/\(item.name)")
            },
            configure: {
                $0.deviceStorage = DeviceStorageClient(freeBytes: { freeBytes })
                $0.connectivity = ConnectivityClient(isOnline: { true }, events: { AsyncStream { _ in } })
            }
        )
    }

    @Test("A sync downloads only when the file fits", arguments: [
        (Int64(0), OfflineDownloadProgress.Phase.failed(L10n.Offline.selectionInsufficientSpace), [String]()),
        (Constants.fileSize - 1, .failed(L10n.Offline.selectionInsufficientSpace), []),
        (Constants.fileSize, .completed, [TestFile.aText]),
        (Constants.fileSize + 1, .completed, [TestFile.aText]),
    ])
    func aSyncDownloadsOnlyWhenTheFileFits(
        freeBytes: Int64,
        phase: OfflineDownloadProgress.Phase,
        expected: [String]
    ) async {
        let downloaded = LockIsolated<[String]>([])
        let run = run(freeBytes: freeBytes, downloaded: downloaded)

        await run.store.send(.resyncButtonTapped).finish()

        #expect(run.phase == phase)
        #expect(downloaded.value == expected)
    }

    @Test
    func pinningAFolderThatDoesNotFitFailsBeforeDownloadingAnything() async {
        let downloaded = LockIsolated<[String]>([])
        let run = run(freeBytes: Constants.fileSize - 1, downloaded: downloaded)

        await run.store.send(.startDownload([folder(Constants.root)])).finish()

        #expect(run.phase == .failed(L10n.Offline.selectionInsufficientSpace))
        #expect(downloaded.value.isEmpty)
    }

    @Test
    func aFolderThatDoesNotFitIsNotLeftPinned() async {
        let offline = pinnedStore([])
        let run = makeRun(
            offline: offline,
            browse: { [self] path in
                listing([file(TestFile.aText, path: path, size: Constants.fileSize)], path: path)
            },
            configure: {
                $0.deviceStorage = DeviceStorageClient(freeBytes: { Constants.fileSize - 1 })
                $0.connectivity = ConnectivityClient(isOnline: { true }, events: { AsyncStream { _ in } })
            }
        )

        await run.store.send(.startDownload([folder(Constants.root)])).finish()

        #expect(run.phase == .failed(L10n.Offline.selectionInsufficientSpace))
        #expect(offline.pinnedRoots().isEmpty)
    }
}
