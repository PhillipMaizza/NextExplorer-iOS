import ComposableArchitecture
import CoreModels
import FilesSupport
@testable import FilesTransfers
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct TransfersFeatureTests {
    private func makeStore(
        _ state: TransfersFeature.State = TransfersFeature.State(),
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<TransfersFeature> {
        TestStore(initialState: state) {
            TransfersFeature()
        } withDependencies: {
            configure(&$0)
        }
    }

    @Test("Opening a queue shows its panel, the other queue replaces it, and nil closes it")
    func sheetPresentation() async {
        let store = makeStore()

        await store.send(.transferSheetPresented(.uploads)) { $0.transferSheet = .uploads }
        await store.send(.transferSheetPresented(.downloads)) { $0.transferSheet = .downloads }
        await store.send(.transferSheetPresented(nil)) { $0.transferSheet = nil }
    }

    @Test("A closed toast stays closed until its queue changes, and Show All opens the panel")
    func closedToasts() async {
        let store = makeStore()

        await store.send(.transferToastClosed(.uploads)) { $0.closedTransfers = [.uploads] }
        await store.send(.transferToastClosed(.downloads)) { $0.closedTransfers = [.uploads, .downloads] }
        await store.send(.queueActivityChanged(.uploads)) { $0.closedTransfers = [.downloads] }
        await store.send(.queueActivityChanged(.uploads))
        await store.send(.transferToastClosed(.uploads)) { $0.closedTransfers = [.uploads, .downloads] }
        await store.send(.queueActivityChanged(.downloads)) { $0.closedTransfers = [.uploads] }
        await store.send(.queueActivityChanged(.downloads))
        await store.send(.queueActivityChanged(.uploads)) { $0.closedTransfers = [] }
        await store.send(.transferToastShowAllButtonTapped(.downloads)) {
            $0.closedTransfers = []
            $0.transferSheet = .downloads
        }
    }

    @Test("An emptied queue closes its own panel and leaves the other one open", arguments: [
        (TransferQueue.uploads, TransferQueue.uploads, true),
        (.downloads, .downloads, true),
        (.uploads, .downloads, false),
        (.downloads, .uploads, false),
    ])
    func emptiedQueue(emptied: TransferQueue, shown: TransferQueue, closes: Bool) async {
        var state = TransfersFeature.State()
        state.transferSheet = shown
        let store = makeStore(state)

        if closes {
            await store.send(.queueEmptied(emptied)) { $0.transferSheet = nil }
        } else {
            await store.send(.queueEmptied(emptied))
        }
    }

    @Test("An emptied queue with no panel open changes nothing")
    func emptiedQueueWithNoPanel() async {
        let store = makeStore()

        await store.send(.queueEmptied(.uploads))
    }

    @Test("A finished upload toasts with the count and an Open action unless the folder is on screen", arguments: [
        (1, false, L10n.Uploads.complete, TestFolder.inbox as String?),
        (2, false, L10n.Uploads.completeMany(2), TestFolder.inbox),
        (1, true, L10n.Uploads.complete, nil),
    ])
    func uploadToast(count: Int, isVisible: Bool, message: String, openDestination: String?) async {
        let store = makeStore()
        let summary = UploadsFeature.FinishSummary(
            uploadedCount: count, failedCount: 0, lastDestination: TestFolder.inbox, changedPaths: [TestFolder.inbox]
        )

        await store.send(.uploadsFinished(summary, isDestinationVisible: isVisible)) {
            $0.uploadToast = TransfersFeature.UploadToast(message: message, openDestination: openDestination)
        }
    }

    @Test("A batch with a failure or nothing uploaded toasts nothing and keeps the toast on screen", arguments: [
        (0, 1), (2, 1), (0, 0),
    ])
    func noUploadToast(uploaded: Int, failed: Int) async {
        var state = TransfersFeature.State()
        let earlier = TransfersFeature.UploadToast(message: "earlier", openDestination: nil)
        state.uploadToast = earlier
        let store = makeStore(state)
        let summary = UploadsFeature.FinishSummary(
            uploadedCount: uploaded, failedCount: failed, lastDestination: TestFolder.inbox, changedPaths: []
        )

        await store.send(.uploadsFinished(summary, isDestinationVisible: false))
        #expect(store.state.uploadToast == earlier)
    }

    @Test("Open on the upload toast clears it and asks for the folder")
    func openTheUploadedFolder() async {
        var state = TransfersFeature.State()
        state.uploadToast = TransfersFeature.UploadToast(message: "done", openDestination: TestFolder.inbox)
        let store = makeStore(state)

        await store.send(.uploadToastOpenButtonTapped(TestFolder.inbox)) { $0.uploadToast = nil }
        await store.receive(\.delegate.openFolder, TestFolder.inbox)
    }

    @Test("Dismissing the upload toast clears it and the download toast")
    func dismissToasts() async {
        var state = TransfersFeature.State()
        state.uploadToast = TransfersFeature.UploadToast(message: "done", openDestination: nil)
        state.downloadToast = "saved"
        let store = makeStore(state)

        await store.send(.uploadToastDismissed) { $0.uploadToast = nil }
        await store.send(.downloadToastDismissed) { $0.downloadToast = nil }
    }

    @Test(
        "Opening the Downloads tab clears the toast, closes only the downloads panel and asks for the tab",
        arguments: [
            (TransferQueue.downloads, true), (.uploads, false),
        ]
    )
    func openDownloads(shown: TransferQueue, closes: Bool) async {
        var state = TransfersFeature.State()
        state.downloadToast = "saved"
        state.transferSheet = shown
        let store = makeStore(state)

        await store.send(.openDownloadsTab) {
            $0.downloadToast = nil
            if closes {
                $0.transferSheet = nil
            }
        }
        await store.receive(\.delegate.showDownloads)
    }

    @Test("The device export confirmation becomes the download toast")
    func deviceExportConfirmation() async {
        var state = TransfersFeature.State()
        state.deviceExport.pendingExportURLs = [URL(fileURLWithPath: TestPath.stagedReportPDF)]
        let store = makeStore(state) { $0.deviceSaver.discard = { _ in } }

        await store.send(.deviceExport(.exportFinished(didSave: true))) { $0.deviceExport.pendingExportURLs = [] }
        await store.receive(\.deviceExport.delegate.confirmed) { $0.downloadToast = L10n.DownloadQueue.savedToDevice }
    }

    #if os(macOS)
        @Test("A saved batch names the folder it landed in, and without a file it only counts", arguments: [
            (1, TestPath.desktopReportPDF as String?, L10n.Browse.downloadSavedTo("Desktop")),
            (3, TestPath.desktopReportPDF, L10n.Browse.downloadSavedAllTo(3, "Desktop")),
            (1, nil, L10n.DownloadQueue.savedOne),
            (3, nil, L10n.DownloadQueue.savedMany(3)),
        ])
        func savedToast(count: Int, path: String?, message: String) async {
            let store = makeStore()
            let url = path.map { URL(fileURLWithPath: $0) }
            let summary = DownloadQueueFeature.FinishSummary(savedCount: count, failedCount: 0, lastSavedURL: url)

            await store.send(.downloadsFinished(summary)) {
                $0.lastSavedDownloadURL = url
                $0.downloadToast = message
            }
        }

        @Test("A batch with a failure or nothing saved shows no toast", arguments: [(1, 1), (0, 0), (0, 1)])
        func noSavedToast(saved: Int, failed: Int) async {
            let store = makeStore()

            await store.send(.downloadsFinished(DownloadQueueFeature.FinishSummary(
                savedCount: saved,
                failedCount: failed
            )))
        }

        @Test("Show in Finder reveals the file the last save wrote, and does nothing before one")
        func reveal() async {
            let revealed = LockIsolated<[URL]>([])
            let saved = URL(fileURLWithPath: TestPath.tmpAText)
            var state = TransfersFeature.State()
            let store = makeStore(state) { $0.finder = FinderClient(reveal: { url in
                revealed.withValue { $0.append(url) }
            }) }

            await store.send(.savedDownloadRevealButtonTapped)
            state.lastSavedDownloadURL = saved
            let withSaved = makeStore(state) { $0.finder = FinderClient(reveal: { url in
                revealed.withValue { $0.append(url) }
            }) }
            await withSaved.send(.savedDownloadRevealButtonTapped)
            await withSaved.finish()
            #expect(revealed.value == [saved])
        }
    #else
        @Test("A drained queue hands its staged files to the device export")
        func downloadsFinishedForwardsToTheExport() async {
            let store = makeStore()
            let staged = URL(fileURLWithPath: TestPath.stagedReportPDF)
            var summary = DownloadQueueFeature.FinishSummary(savedCount: 1, failedCount: 0)
            summary.exportURLs = [staged]

            await store.send(.downloadsFinished(summary))
            await store.receive(\.deviceExport.queueFinished) { $0.deviceExport.pendingExportURLs = [staged] }
        }
    #endif
}
