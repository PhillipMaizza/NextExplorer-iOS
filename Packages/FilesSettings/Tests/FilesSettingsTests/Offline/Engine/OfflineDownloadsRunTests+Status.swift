import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSettingsTestSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension OfflineDownloadsRunTests {
    @Test
    func runningOutOfSpaceFailsTheRunAndRollsBackOnlyTheNewPins() async {
        let offline = pinnedStore(["Old", "New"])
        offline.setInterrupted(true)
        var state = freshState()
        state.pendingPinPaths = ["New"]
        let run = makeRun(state, offline: offline, browse: { [self] path in listing([], path: path) })

        await run.store.send(.insufficientSpace(newPins: ["New"])).finish()

        #expect(run.phase == .failed(L10n.Offline.selectionInsufficientSpace))
        #expect(run.store.state.pendingPinPaths.isEmpty)
        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "Old", isDirectory: true)])
        #expect(offline.wasInterrupted() == false)
    }

    @Test
    func dismissingTheStatusClearsTheFinishedRunWithoutTouchingThePins() async {
        let offline = pinnedStore(["A"])
        let store = makeStore(hold: BrowseHold(), offline: offline, browse: { [self] path in listing([], path: path) })
        await store.send(.failed(TestFailure.capitalBoom)) {
            $0.$progress.withLock { $0.phase = .failed(TestFailure.capitalBoom) }
        }
        await store.receive(\.delegate.runChanged)

        await store.send(.dismissStatusButtonTapped) { $0.$progress.withLock { $0 = OfflineDownloadProgress() } }

        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: "A", isDirectory: true)])
    }
}
