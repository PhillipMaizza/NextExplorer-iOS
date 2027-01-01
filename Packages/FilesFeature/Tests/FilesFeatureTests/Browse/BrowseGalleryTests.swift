import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesPreview
import FilesSupport
import FilesSupportTestSupport
import Foundation
import NXTFoundation
import Testing
import TestUtils

/// The gallery pages through every file of a folder: which files it holds, which viewer each file
/// gets, when the cover may present, and handing a text file to the editor and back.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseGalleryTests {
    private enum Constants {
        static let installer = "installer.dmg"
        static let pointer = "plan.gdoc"
        static let notesText = "Gallery notes"
    }

    private let photo = BrowseFixtures.file(TestFile.aPhoto, in: TestFolder.docs)
    private let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs)
    private let report = BrowseFixtures.file(SampleName.reportPDF, in: TestFolder.docs)
    private let pointer = BrowseFixtures.file(Constants.pointer, in: TestFolder.docs)
    private let folder = BrowseFixtures.folder(SampleName.photos, in: TestFolder.docs)

    private func galleryState(previewing item: FileItem) -> BrowseFeature.State {
        var state = BrowseFixtures.loadedState(TestFolder.docs, items: [folder, photo, notes, pointer, report])
        state.preview.previewItem = item
        return state
    }

    // MARK: Pages

    @Test("The gallery holds every file in list order, without folders or Google Drive stubs")
    func theGalleryHoldsEveryFileInListOrder() {
        let state = galleryState(previewing: report)
        #expect(state.galleryItems(startingAt: report).map(\.name) == [
            TestFile.aPhoto,
            SampleName.notesText,
            SampleName.reportPDF,
        ])
    }

    @Test("A file opened on its own pages alone")
    func aFileOpenedOnItsOwnPagesAlone() {
        let state = BrowseFeature.State.previewHost(
            for: report,
            serverURL: BrowseTestSupport.serverURL,
            folderTitle: TestFolder.docs
        )
        #expect(state.galleryItems(startingAt: report).map(\.name) == [SampleName.reportPDF])
    }

    @Test("A search hit from another folder pages alone, not through the folder on screen")
    func aSearchHitPagesAlone() async {
        let hit = FileItem(
            name: SampleName.vacationJPG,
            path: SampleName.photos,
            dateModified: MockDate.date,
            size: 0,
            kind: TestKind.photo
        )
        let listing = BrowseFixtures.loadedState(TestFolder.docs, items: [folder, photo, notes, pointer, report])
        let store = TestStore(initialState: listing) {
            BrowseFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.offlineFileStore = .inMemory()
        }
        await store.send(.searchResultButtonTapped(SearchResultItem(
            name: hit.name,
            path: SampleName.photos,
            kind: SearchResultItem.fileKind
        )))
        await store.receive(\.preview.outsideListingMarked) {
            $0.preview.previewTraits.set(.outsideListing, to: true)
        }
        await store.receive(.rowButtonTapped(hit))
        await store.receive(\.preview.opened) { $0.preview.previewItem = hit }
        await store.receive(\.offline.previewHitChanged) { $0.offline.previewHitID = hit.id }
        #expect(store.state.galleryItems(startingAt: hit).map(\.name) == [SampleName.vacationJPG])

        await store.send(.previewDismissed)
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
            $0.preview.previewTraits.set(.outsideListing, to: false)
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(\.offline.previewHitChanged) { $0.offline.previewHitID = nil }
        await store.receive(.delegate(.previewClosed))
        #expect(store.state.galleryItems(startingAt: report).map(\.name) == [
            TestFile.aPhoto,
            SampleName.notesText,
            SampleName.reportPDF,
        ])
    }

    @Test("A deleted file leaves the gallery, which moves on or closes when nothing is left")
    func aDeletedFileLeavesTheGallery() {
        var state = galleryState(previewing: notes)
        state.items.remove(id: notes.id)
        #expect(state.galleryItems(startingAt: notes).map(\.name) == [TestFile.aPhoto, SampleName.reportPDF])
        state.items.removeAll()
        #expect(state.galleryItems(startingAt: notes).isEmpty)
    }

    @Test("Each file gets the viewer of its kind")
    func eachFileGetsTheViewerOfItsKind() {
        #expect(PreviewKind(photo) == .image)
        #expect(PreviewKind(report) == .document)
        #expect(PreviewKind(notes) == .text)
        #expect(PreviewKind(BrowseFixtures.file(SampleName.clipMP4)) == .media)
        #expect(PreviewKind(BrowseFixtures.file(TestFile.archive)) == .archive)
        #expect(PreviewKind(BrowseFixtures.file(Constants.installer)) == .unsupported)
    }

    // MARK: Presenting

    @Test("A document holds the cover until its file is fetched, an image opens at once")
    func aDocumentHoldsTheCoverUntilItsFileIsFetched() {
        var state = galleryState(previewing: report)
        #expect(!state.isPreviewContentReady)
        state.preview.previewFileURL = URL(fileURLWithPath: SampleName.reportPDF)
        #expect(state.isPreviewContentReady)
        #expect(galleryState(previewing: photo).isPreviewContentReady)
    }

    @Test("Every file opens in the gallery, the editor only while editing")
    func everyFileOpensInTheGallery() {
        var state = galleryState(previewing: notes)
        #expect(!state.shouldShowTextEditor)
        #if os(iOS)
            #expect(state.isPreviewInGallery)
        #else
            #expect(!state.isPreviewInGallery)
        #endif
        state.preview.previewTraits.set(.editing, to: true)
        #expect(state.shouldShowTextEditor)
        #expect(!state.isPreviewInGallery)
    }

    // MARK: Editing

    @Test("Edit makes the swiped to file the preview and reads it fresh for the editor")
    func editReadsTheSwipedToFileFresh() async {
        let store = BrowseFixtures.store(galleryState(previewing: report)) {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(Constants.notesText) }
        }

        await store.send(.preview(.previewEditButtonTapped(notes))) {
            $0.preview.previewItem = notes
            $0.preview.previewTraits.set(.editing, to: true)
            $0.preview.textPhase = .loading
        }
        #expect(store.state.isPreviewContentReady)
        await store.receive(\.preview.textContentResponse) {
            $0.preview.textPhase = .loaded
            $0.preview.textContent = Constants.notesText
        }
    }

    @Test("Closing the editor goes back to the gallery and keeps the text")
    func closingTheEditorGoesBackToTheGallery() async {
        var state = galleryState(previewing: notes)
        state.preview.previewTraits.set(.editing, to: true)
        state.preview.textContent = Constants.notesText
        state.preview.textPhase = .loaded
        state.preview.textSaveError = FilesClientError.changedOnServer.userMessage
        let store = BrowseFixtures.store(state)

        await store.send(.preview(.previewEditorClosed)) {
            $0.preview.previewTraits.set(.editing, to: false)
            $0.preview.textSaveError = nil
        }
        #expect(store.state.previewItem == notes)
        #expect(!store.state.shouldShowTextEditor)
    }

    @Test("Closing the cover while editing ends editing")
    func closingTheCoverWhileEditingEndsEditing() async {
        var state = galleryState(previewing: notes)
        state.preview.previewTraits.set(.editing, to: true)
        state.preview.textContent = Constants.notesText
        state.preview.textPhase = .loaded
        let store = BrowseFixtures.store(state)

        await store.send(.previewDismissed)
        await store.receive(\.preview.dismissed) {
            $0.preview.previewItem = nil
            $0.preview.previewTraits.set(.editing, to: false)
            $0.preview.textContent = nil
            $0.preview.textPhase = .idle
        }
        await store.receive(\.preview.delegate.closed)
        await store.receive(.delegate(.previewClosed))
    }

    @Test("Opening another file from the list leaves the editor")
    func openingAnotherFileLeavesTheEditor() async {
        var state = galleryState(previewing: notes)
        state.preview.previewTraits.set(.editing, to: true)
        let store = BrowseFixtures.store(state)

        await store.send(.rowButtonTapped(photo))
        await store.receive(\.preview.opened) {
            $0.preview.previewItem = photo
            $0.preview.previewTraits.set(.editing, to: false)
        }
    }
}
