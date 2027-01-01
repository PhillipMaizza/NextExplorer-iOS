import ComposableArchitecture
import FilesClient
@testable import FilesFeature
import FilesSettings
import FilesSupport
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
        let item = download(TestFile.aPDF)
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() }

        await store.send(.savedFile(.downloadPreviewButtonTapped(item))) { $0.savedFile.previewedDownload = item }
        await store.send(.savedFile(.binding(.set(\.previewedDownload, nil)))) { $0.savedFile.previewedDownload = nil }
    }

    @Test
    func renameAndDeleteFromThePreviewCloseItFirst() async {
        let item = download(TestFile.aPDF)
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
        let item = download(TestFile.aPDF)
        var initial = OfflineTabFeature.State()
        initial.savedFile.renameItem = item
        let store = TestStore(initialState: initial) { OfflineTabFeature() }

        await store.send(.savedFile(.binding(.set(\.renameItem, nil)))) { $0.savedFile.renameItem = nil }
    }

    @Test
    func theDeleteTitlesNameTheFileOrCountTheSelection() {
        let first = download(TestFile.aPDF)
        let second = download(TestFile.bPDF)
        var state = OfflineTabFeature.State()
        state.downloads = [first, second]
        state.savedFile.deleteConfirmationItem = first
        #expect(state.deleteConfirmationTitle == OfflineRemovalRequest.title(names: [TestFile.aPDF]))

        state.selectedDownloadIDs = [second.id]
        #expect(state.bulkDeleteConfirmationTitle == OfflineRemovalRequest.title(names: [TestFile.bPDF]))
        state.selectedDownloadIDs = [first.id, second.id]
        #expect(state.bulkDeleteConfirmationTitle == OfflineRemovalRequest.title(names: [TestFile.aPDF, TestFile.bPDF]))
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

    @Test
    func sharingHandsTheKeptAndSavedFilesToTheShareSheet() async {
        let kept = URL(fileURLWithPath: "\(TestPath.tmpDownloads)kept.pdf")
        let saved = download(TestFile.aPDF)
        var initial = OfflineTabFeature.State()
        initial.downloads = [saved]
        initial.isSelecting = true
        initial.selectedDownloadIDs = [saved.id]
        let store = TestStore(initialState: initial) { OfflineTabFeature() } withDependencies: {
            $0.offlineFileStore = .inMemory(localURLs: [TestFile.aPhoto: kept])
        }

        await store.send(.shareButtonTapped(pinnedPaths: [TestFile.aPhoto], saved: [saved.url]))
        await store.receive(.shareResolved([kept, saved.url])) {
            $0.isSelecting = false
            $0.selectedDownloadIDs = []
            $0.keptShare = KeptFilesShare(urls: [kept, saved.url])
        }
        await store.send(.shareDismissed) { $0.keptShare = nil }
    }

    @Test
    func sharingAFileThatIsNotKeptYetSaysSo() async {
        let store = TestStore(initialState: OfflineTabFeature.State()) { OfflineTabFeature() } withDependencies: {
            $0.offlineFileStore = .inMemory()
        }

        await store.send(.shareButtonTapped(pinnedPaths: [TestFile.aPhoto], saved: []))
        await store.receive(.shareResolved([])) { $0.actionErrorMessage = L10n.Offline.shareNotKept }
    }
}
