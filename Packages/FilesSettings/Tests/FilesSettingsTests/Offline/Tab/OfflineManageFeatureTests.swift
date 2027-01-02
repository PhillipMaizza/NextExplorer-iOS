import ComposableArchitecture
import FilesClient
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineManageFeatureTests {
    private let docs = OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)
    private let photo = OfflinePinnedRoot(path: TestFile.aPhoto, isDirectory: false)

    private func usages() -> [OfflinePinnedRootUsage] {
        [OfflinePinnedRootUsage(root: docs, sizeBytes: 100), OfflinePinnedRootUsage(root: photo, sizeBytes: 50)]
    }

    private func offlineStore() -> OfflineFileStore {
        var offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([docs, photo])
        let measured = usages()
        let roots = offline.pinnedRoots
        offline.pinnedRootUsages = { measured.filter { roots().contains($0.root) } }
        return offline
    }

    @Test("A folder kept twice is listed once")
    func aRepeatedFolderIsListedOnce() async {
        let kept = OfflinePinnedRootUsage(root: docs, sizeBytes: 100)
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        }

        await store.send(.usagesLoaded([kept, kept])) {
            $0.phase = .loaded
            $0.usages = [kept]
        }
    }

    @Test
    func onAppearListsWhatIsKeptAtOnceAndMeasuresTheFoldersAfter() async {
        let copy = OfflineCopyMetadata(dateModified: MockDate.date, size: 50)
        var offline = OfflineFileStore.inMemory(copyMetadata: [photo.path: copy])
        offline.setPinnedRoots([docs, photo])
        let seeded = usages()
        offline.pinnedRootUsages = { seeded }
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.onAppear) {
            $0.phase = .loaded
            $0.usages = [
                OfflinePinnedRootUsage(root: docs, sizeBytes: nil),
                OfflinePinnedRootUsage(root: photo, sizeBytes: 50, copy: copy),
            ]
            #expect($0.totalBytes == nil)
        }
        await store.receive(\.usagesLoaded) { $0.usages = IdentifiedArray(uniqueElements: seeded) }
        #expect(store.state.totalBytes == 150)
    }

    @Test
    func appearingAgainKeepsTheSizesAlreadyKnownAndDropsWhatIsNoLongerKept() async {
        let offline = offlineStore()
        offline.setPinnedRoots([photo])
        let store = loadedStore(offline: offline)

        await store.send(.onAppear) {
            $0.phase = .loaded
            $0.usages = [OfflinePinnedRootUsage(root: photo, sizeBytes: 50)]
        }
        await store.receive(\.usagesLoaded)
    }

    @Test("A run that ended reloads the sizes, also one that failed after saving some files", arguments: [
        OfflineDownloadProgress.Phase.completed,
        .failed(TestFailure.serverDown),
    ])
    func anEndedRunReloadsTheSizes(phase: OfflineDownloadProgress.Phase) async {
        var offline = offlineStore()
        let seeded = usages()
        offline.pinnedRootUsages = { seeded }
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineRunPhaseChanged(phase))
        await store.receive(\.usagesLoaded) {
            $0.phase = .loaded
            $0.usages = IdentifiedArray(uniqueElements: seeded)
        }
    }

    @Test(arguments: [
        OfflineDownloadProgress.Phase.idle,
        .preparing,
        .downloading,
        .waitingForNetwork,
    ])
    func aRunThatHasNotEndedLeavesTheSizesAlone(phase: OfflineDownloadProgress.Phase) async {
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offlineStore()
        }

        await store.send(.offlineRunPhaseChanged(phase))
    }

    @Test("A file kept inside a folder that is kept too counts once, unless the folder leaves it out", arguments: [
        ([], 100),
        (["\(TestFolder.docs)/\(TestFile.aText)"], 130),
    ] as [([String], Int64)])
    func aPinInsideAPinnedFolderCountsOnce(excluded: [String], total: Int64) {
        var state = OfflineManageFeature.State()
        let folder = OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true, excludedPaths: excluded)
        let file = OfflinePinnedRoot(path: "\(TestFolder.docs)/\(TestFile.aText)", isDirectory: false)
        state.usages = [
            OfflinePinnedRootUsage(root: folder, sizeBytes: 100),
            OfflinePinnedRootUsage(root: file, sizeBytes: 30),
        ]
        #expect(state.totalBytes == total)
    }

    @Test
    func onAppearWithNothingPinnedLeavesTheListEmpty() async {
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = .inMemory()
        }

        await store.send(.onAppear) { $0.phase = .loaded }
        await store.receive(\.usagesLoaded)
        #expect(store.state.isEmpty)
        #expect(store.state.totalBytes == 0)
    }

    private func loadedStore(offline: OfflineFileStore) -> TestStoreOf<OfflineManageFeature> {
        var state = OfflineManageFeature.State()
        state.usages = IdentifiedArray(uniqueElements: usages())
        return TestStore(initialState: state) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offline
        }
    }

    @Test
    func confirmingTheRemovalUnpinsTheRootAndNotifies() async {
        let offline = offlineStore()
        let store = loadedStore(offline: offline)

        await store.send(.removeButtonTapped(path: TestFolder.docs)) {
            $0.removal = OfflineRemovalRequest(paths: [TestFolder.docs], names: [TestFolder.docs])
        }
        await store.send(.removeConfirmed) {
            $0.removal = nil
            $0.usages.remove(id: TestFolder.docs)
        }
        await store.receive(.delegate(.changed))
        await store.receive(\.usagesLoaded) { $0.phase = .loaded }
        await store.finish()

        #expect(offline.pinnedRoots() == [OfflinePinnedRoot(path: TestFile.aPhoto, isDirectory: false)])
        #expect(store.state.totalBytes == 50)
    }

    @Test
    func cancellingTheRemovalKeepsEverything() async {
        let offline = offlineStore()
        let store = loadedStore(offline: offline)

        await store.send(.removeButtonTapped(path: TestFolder.docs)) {
            $0.removal = OfflineRemovalRequest(paths: [TestFolder.docs], names: [TestFolder.docs])
        }
        await store.send(.removeCancelled) { $0.removal = nil }

        #expect(offline.pinnedRoots().count == 2)
        #expect(store.state.usages.count == 2)
    }

    @Test
    func removingSeveralRowsAsksOnceForAllOfThem() async {
        let offline = offlineStore()
        let store = loadedStore(offline: offline)
        let paths = [TestFolder.docs, TestFile.aPhoto]

        await store.send(.removeSelectionButtonTapped(paths: paths)) {
            $0.removal = OfflineRemovalRequest(paths: paths, names: [TestFolder.docs, TestFile.aPhoto])
        }
        await store.send(.removeConfirmed) {
            $0.removal = nil
            $0.usages = []
        }
        await store.receive(.delegate(.changed))
        await store.receive(\.usagesLoaded) { $0.phase = .loaded }
        await store.finish()

        #expect(offline.pinnedRoots().isEmpty)
    }

    @Test
    func removingAPathThatIsNotListedAsksNothing() async {
        let store = loadedStore(offline: offlineStore())

        await store.send(.removeButtonTapped(path: TestFolder.elsewhere))
        await store.send(.removeConfirmed)
    }

    @Test
    func removingASelectionDropsItsRootsAndAnnouncesTheChange() async {
        let offline = offlineStore()
        var state = OfflineManageFeature.State()
        state.usages = .init(uniqueElements: usages())
        let store = TestStore(initialState: state) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.selectionRemoved(paths: [docs.path])) { $0.usages.remove(id: docs.path) }
        await store.receive(.delegate(.changed))
        await store.receive(\.usagesLoaded) { $0.phase = .loaded }
        #expect(offline.pinnedRoots() == [photo])
    }

    @Test
    func chooseFilesAsksForThePicker() async {
        let store = TestStore(initialState: OfflineManageFeature.State()) { OfflineManageFeature() }

        await store.send(.chooseFilesButtonTapped)
        await store.receive(.delegate(.pickerRequested))
    }
}
