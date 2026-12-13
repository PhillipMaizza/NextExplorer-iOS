import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineSettingsFeatureTests {
    private func makeState(size: Int64 = 0) -> OfflineSettingsFeature.State {
        OfflineSettingsFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            offlineSize: size,
            removeOfflinePhase: .idle
        )
    }

    private func makeStore(
        state: OfflineSettingsFeature.State? = nil,
        size: @escaping @Sendable () -> Int64 = { 0 }
    ) -> TestStoreOf<OfflineSettingsFeature> {
        TestStore(initialState: state ?? makeState()) {
            OfflineSettingsFeature()
        } withDependencies: {
            $0.offlineFileStore = .inMemory(copyMetadata: [:])
            $0.offlineFileStore.totalSizeBytes = size
        }
    }

    @Test
    func appearingReadsTheStoreSize() async {
        let store = makeStore { 42 }

        await store.send(.appeared)
        await store.receive(\.offlineSizeResponse) { $0.offlineSize = 42 }
    }

    @Test
    func refreshingReadsTheStoreSizeAgain() async {
        let store = makeStore(state: makeState(size: 1)) { 7 }

        await store.send(.refreshOfflineSize)
        await store.receive(\.offlineSizeResponse) { $0.offlineSize = 7 }
    }

    @Test
    func aSizeResponseFillsInTheSize() async {
        let store = makeStore()

        await store.send(.offlineSizeResponse(9)) { $0.offlineSize = 9 }
    }

    @Test
    func removingAsksFirstThenZeroesTheSizeAndTellsTheEngine() async {
        let store = makeStore(state: makeState(size: 9))

        await store.send(.removeOfflineButtonTapped) { $0.removeOfflinePhase = .confirming }
        await store.send(.removeOfflineCancelled) { $0.removeOfflinePhase = .idle }
        await store.send(.removeOfflineConfirmed) { $0.offlineSize = 0 }
        await store.receive(\.delegate, .removeOfflineFiles)
    }

    @Test
    func theButtonsHandTheirIntentToTheEngine() async {
        let store = makeStore()

        await store.send(.cancelOfflineDownloadButtonTapped)
        await store.receive(\.delegate, .cancelOfflineDownload)
        await store.send(.openDownloadQueueButtonTapped)
        await store.receive(\.delegate, .openDownloadQueue)
        await store.send(.resyncOfflineButtonTapped)
        await store.receive(\.delegate, .resyncOffline)
    }

    @Test
    func openingTheDownloadQueueRaisesTheMainWindow() async {
        let raised = LockIsolated(0)
        let store = makeStore()
        store.dependencies.mainWindow.bringForward = { raised.withValue { $0 += 1 } }

        await store.send(.openDownloadQueueButtonTapped)
        await store.receive(\.delegate, .openDownloadQueue)

        #expect(raised.value == 1)
    }

    @Test
    func theConfirmedPickIsHandedToTheEngineAndClosesThePicker() async {
        let picked = [BrowseFixtures.folder(TestFolder.docs)]
        let store = makeStore()
        await store.send(.offlineDownloadButtonTapped) {
            $0.offlineSelection = OfflineSelectionFeature.State(serverURL: SettingsTestSupport.serverURL)
        }

        await store.send(.offlineSelection(.presented(.delegate(.confirmed(picked))))) {
            $0.offlineSelection = nil
        }
        await store.receive(\.delegate, .startOfflineDownload(picked))
    }

    @Test
    func cancellingThePickerClosesItWithoutStartingADownload() async {
        let store = makeStore()
        await store.send(.offlineDownloadButtonTapped) {
            $0.offlineSelection = OfflineSelectionFeature.State(serverURL: SettingsTestSupport.serverURL)
        }

        await store.send(.offlineSelection(.presented(.delegate(.cancelled)))) {
            $0.offlineSelection = nil
        }
    }

    @Test
    func dismissingThePickerBySwipeClosesIt() async {
        let store = makeStore()
        await store.send(.offlineDownloadButtonTapped) {
            $0.offlineSelection = OfflineSelectionFeature.State(serverURL: SettingsTestSupport.serverURL)
        }

        await store.send(.offlineSelection(.dismiss)) { $0.offlineSelection = nil }
    }

    @Test
    func changingTheManageListRereadsTheSizeAndTellsTheEngine() async {
        let store = makeStore { 3 }
        await store.send(.offlineManageButtonTapped) {
            $0.offlineManage = OfflineManageFeature.State()
        }

        await store.send(.offlineManage(.presented(.delegate(.changed))))
        await store.receive(\.refreshOfflineSize)
        await store.receive(\.delegate, .offlineRootsRemoved)
        await store.receive(\.offlineSizeResponse) { $0.offlineSize = 3 }
    }

    @Test
    func leavingTheManageListClosesIt() async {
        let store = makeStore()
        await store.send(.offlineManageButtonTapped) {
            $0.offlineManage = OfflineManageFeature.State()
        }

        await store.send(.offlineManage(.dismiss)) { $0.offlineManage = nil }
    }

    @Test
    func thePickerHandlesItsOwnActions() async {
        let store = makeStore()
        let note = FileItem(name: TestFile.aText, path: "", dateModified: MockDate.date, size: 100, kind: TestKind.text)
        await store.send(.offlineDownloadButtonTapped) {
            $0.offlineSelection = OfflineSelectionFeature.State(serverURL: SettingsTestSupport.serverURL)
        }

        await store.send(.offlineSelection(.presented(.selectionToggled(note)))) {
            $0.offlineSelection?.selection[note.id] = note
        }
    }

    @Test
    func theManageListHandlesItsOwnActions() async {
        let store = makeStore()
        await store.send(.offlineManageButtonTapped) {
            $0.offlineManage = OfflineManageFeature.State()
        }

        await store.send(.offlineManage(.presented(.removeCancelled)))
    }
}
