import ComposableArchitecture
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DeviceExportFeatureTests {
    private let staged = URL(fileURLWithPath: TestPath.stagedReportPDF)
    private let otherStaged = URL(fileURLWithPath: "/staged/photo.png")

    private func makeStore(
        _ state: DeviceExportFeature.State = DeviceExportFeature.State(),
        discarded: LockIsolated<[[URL]]> = LockIsolated([])
    ) -> TestStoreOf<DeviceExportFeature> {
        TestStore(initialState: state) {
            DeviceExportFeature()
        } withDependencies: {
            $0.deviceSaver.discard = { urls in discarded.withValue { $0.append(urls) } }
        }
    }

    private func summary(
        failed: Int = 0,
        photos: Int = 0,
        exports: [URL] = [],
        shares: [URL] = []
    ) -> DownloadQueueFeature.FinishSummary {
        var summary = DownloadQueueFeature.FinishSummary(savedCount: 1, failedCount: failed)
        summary.photosCount = photos
        summary.exportURLs = exports
        summary.shareURLs = shares
        return summary
    }

    @Test("Staged files for the share sheet wait for it, and a second batch joins the first")
    func sharesAccumulate() async {
        let store = makeStore()

        await store.send(.queueFinished(summary(shares: [staged]))) {
            $0.pendingShare = KeptFilesShare(urls: [staged])
        }
        await store.send(.queueFinished(summary(shares: [otherStaged]))) {
            $0.pendingShare = KeptFilesShare(urls: [staged, otherStaged])
        }
    }

    @Test("Staged files for the Save to Files panel wait for it, and a second batch joins the first")
    func exportsAccumulate() async {
        let store = makeStore()

        await store.send(.queueFinished(summary(exports: [staged]))) { $0.pendingExportURLs = [staged] }
        await store
            .send(.queueFinished(summary(exports: [otherStaged]))) { $0.pendingExportURLs = [staged, otherStaged] }
    }

    @Test("A failure beside staged files still stages them")
    func aFailureBesideExportsStillStagesThem() async {
        let store = makeStore()

        await store.send(.queueFinished(summary(failed: 1, exports: [staged]))) { $0.pendingExportURLs = [staged] }
    }

    @Test("Pictures saved to Photos confirm once, and only when nothing else was staged and nothing failed")
    func photosConfirm() async {
        let store = makeStore()

        await store.send(.queueFinished(summary(photos: 2)))
        await store.receive(\.delegate.confirmed, L10n.DownloadQueue.savedToPhotos)
    }

    @Test(
        "No Photos confirmation beside a failure, an export or a share",
        arguments: [
            (1, [URL](), [URL]()),
            (0, [URL(fileURLWithPath: TestPath.stagedReportPDF)], [URL]()),
            (0, [URL](), [URL(fileURLWithPath: TestPath.stagedReportPDF)]),
        ]
    )
    func photosStayQuiet(failed: Int, exports: [URL], shares: [URL]) async {
        let store = makeStore()

        let finished = summary(failed: failed, photos: 1, exports: exports, shares: shares)
        if exports.isEmpty, shares.isEmpty {
            await store.send(.queueFinished(finished))
        } else {
            await store.send(.queueFinished(finished)) {
                if !exports.isEmpty {
                    $0.pendingExportURLs = exports
                }
                if !shares.isEmpty {
                    $0.pendingShare = KeptFilesShare(urls: shares)
                }
            }
        }
    }

    @Test("A batch that saved nothing to the device changes nothing")
    func emptyBatchChangesNothing() async {
        let store = makeStore()

        await store.send(.queueFinished(summary()))
    }

    @Test("Saving from the export panel confirms, drops the staged copy and clears the list")
    func exportSaved() async {
        let discarded = LockIsolated<[[URL]]>([])
        var state = DeviceExportFeature.State()
        state.pendingExportURLs = [staged, otherStaged]
        let store = makeStore(state, discarded: discarded)

        await store.send(.exportFinished(didSave: true)) { $0.pendingExportURLs = [] }
        await store.receive(\.delegate.confirmed, L10n.DownloadQueue.savedToDevice)
        #expect(discarded.value == [[staged, otherStaged]])
    }

    @Test("Cancelling the export panel drops the staged copy without a confirmation")
    func exportCancelled() async {
        let discarded = LockIsolated<[[URL]]>([])
        var state = DeviceExportFeature.State()
        state.pendingExportURLs = [staged]
        let store = makeStore(state, discarded: discarded)

        await store.send(.exportFinished(didSave: false)) { $0.pendingExportURLs = [] }
        #expect(discarded.value == [[staged]])
    }

    @Test("Closing the share sheet drops what it showed, and closing it again drops nothing")
    func shareFinished() async {
        let discarded = LockIsolated<[[URL]]>([])
        var state = DeviceExportFeature.State()
        state.pendingShare = KeptFilesShare(urls: [staged])
        let store = makeStore(state, discarded: discarded)

        await store.send(.shareFinished) { $0.pendingShare = nil }
        await store.send(.shareFinished)
        #expect(discarded.value == [[staged], []])
    }
}
