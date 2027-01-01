import CoreModels
@testable import FilesTrash
import Foundation
import Testing
import TestUtils

struct TrashStateRulesTests {
    private let report = TrashItem(id: "t1", name: SampleName.reportPDF)
    private let photos = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true)

    private func state() -> TrashFeature.State {
        var state = TrashFeature.State(serverURL: TestHost.serverURL)
        state.items = [report, photos]
        return state
    }

    @Test("The trash is busy while a delete for good runs or a restore is under way, not while asking", arguments: [
        (ConfirmPhase.idle, TrashRestoreFeature.Phase.idle, false),
        (.confirming, .idle, false),
        (.running, .idle, true),
        (.idle, .inPlace, true),
        (.idle, .toFolder(progress: 0.5), true),
        (.running, .inPlace, true),
    ])
    func busyFollowsRunningWork(confirm: ConfirmPhase, restore: TrashRestoreFeature.Phase, isBusy: Bool) {
        var state = state()
        state.confirmPhase = confirm
        state.restore.phase = restore

        #expect(state.isBusy == isBusy)
    }

    @Test("The selected items are the listed items whose ids are selected, in list order")
    func selectedItemsFollowTheIDs() {
        var state = state()
        state.selectedIDs = [photos.id]
        #expect(state.selectedItems == [photos])

        state.selectedIDs = [photos.id, report.id, TestValue.gone]
        #expect(state.selectedItems == [report, photos])

        state.selectedIDs = []
        #expect(state.selectedItems.isEmpty)
    }
}
