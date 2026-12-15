import ComposableArchitecture
import FilesClient
@testable import FilesFeature
import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabPresentationTests {
    private func download(_ name: String) -> LocalDownload {
        LocalDownload(
            url: URL(fileURLWithPath: "\(TestPath.tmpDownloads)\(name)"),
            fileName: name,
            size: 10,
            modifiedDate: MockDate.date
        )
    }

    @Test
    func aPreviewOpensFromARowAndClosesThroughItsBinding() async {
        let item = download("a.pdf")
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() }

        await store.send(.savedFile(.downloadPreviewButtonTapped(item))) { $0.savedFile.previewedDownload = item }
        await store.send(.savedFile(.binding(.set(\.previewedDownload, nil)))) { $0.savedFile.previewedDownload = nil }
    }

    @Test
    func renameAndDeleteFromThePreviewCloseItFirst() async {
        let item = download("a.pdf")
        var initial = OfflineTabFeature.State()
        initial.savedFile.previewedDownload = item
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.savedFile(.renameButtonTapped(item))) {
            $0.savedFile.previewedDownload = nil
            $0.savedFile.renameItem = item
        }
        await store.send(.savedFile(.downloadPreviewButtonTapped(item))) { $0.savedFile.previewedDownload = item }
        await store.send(.savedFile(.deleteButtonTapped(item))) {
            $0.savedFile.previewedDownload = nil
            $0.savedFile.deleteConfirmationItem = item
        }
    }

    @Test
    func theSortSheetOpensAndClosesThroughItsBinding() async {
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() }

        await store.send(.sortSheetButtonTapped) { $0.isSortSheetPresented = true }
        await store.send(.binding(.set(\.isSortSheetPresented, false))) { $0.isSortSheetPresented = false }
    }

    @Test
    func closingTheRenameSheetThroughItsBindingClearsTheItem() async {
        let item = download("a.pdf")
        var initial = OfflineTabFeature.State()
        initial.savedFile.renameItem = item
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.savedFile(.binding(.set(\.renameItem, nil)))) { $0.savedFile.renameItem = nil }
    }

    @Test
    func theDeleteTitlesNameTheFileOrCountTheSelection() {
        let first = download("a.pdf")
        let second = download("b.pdf")
        var state = OfflineTabFeature.State()
        state.downloads = [first, second]
        #expect(state.deleteConfirmationTitle == L10n.Downloads.deleteConfirmTitle)
        state.savedFile.deleteConfirmationItem = first
        #expect(state.deleteConfirmationTitle == L10n.Downloads.deleteConfirmOne("a.pdf"))

        state.selectedDownloadIDs = [second.id]
        #expect(state.bulkDeleteConfirmationTitle == L10n.Downloads.deleteConfirmOne("b.pdf"))
        state.selectedDownloadIDs = [first.id, second.id]
        #expect(state.bulkDeleteConfirmationTitle == L10n.Downloads.deleteConfirmMany(2))
    }

    @Test
    func aFinishedRunReadsThePinnedItemsAgainAndOtherPhasesDoNot() async {
        let docs = OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true)
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([docs])
        let store = TestStore(initialState: OfflineManageFeature.State()) {
            OfflineManageFeature()
        } withDependencies: {
            $0.offlineFileStore = offline
        }

        await store.send(.offlineRunPhaseChanged(.downloading))
        await store.send(.offlineRunPhaseChanged(.completed))
        await store.receive(\.usagesLoaded) {
            $0.phase = .loaded
            $0.usages = [OfflinePinnedRootUsage(root: docs, sizeBytes: 0)]
        }
    }
}
