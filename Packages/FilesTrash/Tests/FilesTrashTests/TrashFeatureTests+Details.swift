import ComposableArchitecture
@testable import FilesTrash
import Testing

extension TrashFeatureTests {
    @Test("Details open and close")
    func details() async {
        let store = store(loadedState([report]))

        #expect(store.state.tapAction(photos) == .itemButtonTapped(photos))
        #expect(
            store.state.tapAction(report) == .detailsButtonTapped(report),
            "a file with no preview shows its details"
        )
        await store.send(.detailsButtonTapped(report)) { $0.details = report }
        await store.send(.detailsDismissed) { $0.details = nil }
        await store.send(.openedItemActionTapped(.restore))
    }

    @Test("Delete from the details closes them first, then asks")
    func deleteFromDetails() async {
        let clock = TestClock()
        var state = loadedState([report])
        state.details = report
        let store = store(state) { $0.continuousClock = clock }

        await store.send(.openedItemActionTapped(.deletePermanently)) { $0.details = nil }
        await clock.advance(by: TrashFeature.sheetCloseDelay)
        await store.receive(.deletePermanentlyButtonTapped([report])) {
            $0.confirmation = .purge([report])
            $0.confirmPhase = .confirming
        }
    }
}
