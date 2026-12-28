import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesPreview
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowsePreviewFeatureTests {
    let notes = BrowseFixtures.file(SampleName.notesText, in: TestFolder.docs, size: TestFile.byteCount)

    func previewing() -> BrowsePreviewFeature.State {
        var state = BrowsePreviewFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        state.previewItem = notes
        state.textContent = TestValue.helloWorld
        state.textPhase = .loaded
        return state
    }

    @Test("A save of the open file shows the saved text and tells the screen the new size")
    func aSaveTellsTheScreen() async {
        let edited = TestValue.helloWorld + TestValue.helloWorld
        let size = Int64(edited.utf8.count)
        let store = TestStore(initialState: previewing()) { BrowsePreviewFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
            $0.filesClient.saveTextContent = { _, _, text in text }
        }

        await store.send(.textSaveButtonTapped(edited))
        await store.receive(.delegate(.saveRequested(edited)))
        await store.send(.textSaveConfirmed(edited)) {
            $0.savingTexts = [notes.id: edited]
        }
        await store.receive(\.textSaveResponse) {
            $0.savingTexts = [:]
            $0.textContent = edited
            $0.previewItem = notes.changing(dateModified: MockDate.date, size: size)
            $0.textPreview.notice = .saved
        }
        await store.receive(.delegate(.saved(path: notes.id, dateModified: MockDate.date, size: size)))
    }

    @Test("Saving text into a new or copied file takes its creation off the undo list, so Undo cannot delete the text")
    func aSaveForgetsTheCreationOfItsFile() async {
        @Shared(.inMemory(FileUndoEntry.sharedKey)) var undoStack: [FileUndoEntry] = []
        let other = FileUndoEntry(.renamed(notes, previousName: SampleName.reportPDF))
        $undoStack.withLock { $0 = [FileUndoEntry(.madeNew(notes)), FileUndoEntry(.created([notes])), other] }
        var initial = previewing()
        initial.previewItem = nil
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() } withDependencies: {
            $0.date = .constant(MockDate.date)
        }

        await store.send(.textSaveResponse(path: notes.id, result: .success(EditorText(TestValue.hello))))
        await store.receive(\.delegate.saved)

        #expect(undoStack == [other])
    }

    @Test("A save that fails after its file closed is handed to the screen to show")
    func aFailedSaveOfAClosedFileGoesUp() async {
        var initial = previewing()
        initial.previewItem = nil
        initial.savingTexts = [notes.id: TestValue.helloWorld]
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() }

        await store.send(.textSaveResponse(path: notes.id, result: .failure(.offline))) {
            $0.savingTexts = [:]
        }
        await store.receive(.delegate(.saveFailed(FilesClientError.offline.userMessage)))
    }

    @Test("Discarding the text of a file opened on its own asks the screen to close the preview")
    func discardAsksTheScreenToClose() async {
        var initial = previewing()
        initial.textPreview.closeFlow = .confirming
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() }

        await store.send(.textPreview(.discardAndClose)) {
            $0.textPreview.closeFlow = .idle
        }
        await store.receive(\.delegate.dismissRequested)
    }

    @Test("A save without an open file asks nothing of the screen")
    func aSaveWithoutAFileIsIgnored() async {
        let store = TestStore(initialState: .init(
            serverURL: BrowseTestSupport.serverURL,
            directoryPath: TestFolder.docs
        )) {
            BrowsePreviewFeature()
        }

        await store.send(.textSaveButtonTapped(TestValue.helloWorld))
    }

    @Test("Closing clears the file, its text and the chrome, and stops its reads")
    func closeClearsEverything() async {
        var initial = previewing()
        initial.previewTraits = [.editing, .outsideListing]
        initial.newlyCreatedFileID = notes.id
        initial.gallery.controls = .hidden
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() }

        await store.send(.dismissed) {
            $0 = BrowsePreviewFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: TestFolder.docs)
        }
        await store.receive(\.delegate.closed)
    }
}

extension BrowsePreviewFeatureTests {
    @Test("Retry after a failed text load asks the server again and shows the fresh text")
    func retryReloadsTheText() async {
        var initial = previewing()
        initial.textContent = nil
        initial.textPhase = .failed(FilesClientError.server(statusCode: 500).userMessage)
        let store = TestStore(initialState: initial) {
            BrowsePreviewFeature()
        } withDependencies: {
            $0.filesClient.fetchTextContent = { _, _ in EditorText(TestValue.helloWorld) }
        }

        await store.send(.textContentRetryButtonTapped) { $0.textPhase = .loading }
        await store.receive(\.textContentResponse.success) {
            $0.textPhase = .loaded
            $0.textContent = TestValue.helloWorld
        }
    }

    @Test("Retry with no file open does nothing")
    func retryWithoutAFileDoesNothing() async {
        var initial = previewing()
        initial.previewItem = nil
        let store = TestStore(initialState: initial) { BrowsePreviewFeature() }

        await store.send(.textContentRetryButtonTapped)
    }
}

extension BrowsePreviewFeatureTests {
    @Test("Dismissing the saved notice hides it and leaves the text alone")
    func dismissingTheNoticeHidesIt() async {
        var state = previewing()
        state.textPreview.notice = .saved
        let store = TestStore(initialState: state) { BrowsePreviewFeature() }

        await store.send(.textPreview(.noticeDismissed)) { $0.textPreview.notice = .hidden }
        #expect(store.state.textContent == TestValue.helloWorld)
    }
}

extension BrowsePreviewFeatureTests {
    @Test("Typing keeps an edit buffer until the content is replaced")
    func theDraftFollowsTypingAndResets() async {
        let store = TestStore(initialState: previewing()) { BrowsePreviewFeature() }

        await store.send(.textPreview(.draftEdited("a"))) { $0.textPreview.draft = "a" }
        await store.send(.textPreview(.draftEdited("ab"))) { $0.textPreview.draft = "ab" }
        await store.send(.textPreview(.discardAndClose)) { $0.textPreview.draft = nil }
        await store.receive(.delegate(.dismissRequested))
    }

    @Test("Dismissing the close alert cancels only while it is asking")
    func theCloseAlertCancelsOnlyWhileAsking() async {
        var asking = previewing()
        asking.textPreview.closeFlow = .confirming
        let store = TestStore(initialState: asking) { BrowsePreviewFeature() }
        await store.send(.textPreview(.closeAlertDismissed)) { $0.textPreview.closeFlow = .idle }

        var saving = previewing()
        saving.textPreview.closeFlow = .savingThenClosing
        let savingStore = TestStore(initialState: saving) { BrowsePreviewFeature() }
        await savingStore.send(.textPreview(.closeAlertDismissed))
    }
}

extension BrowsePreviewFeatureTests {
    @Test("Loaded content replaces the edit buffer")
    func loadedContentClearsTheDraft() async {
        var state = previewing()
        state.textPreview.draft = "typed"
        let store = TestStore(initialState: state) { BrowsePreviewFeature() }

        await store.send(.textContentResponse(.success(EditorText(TestValue.fresh)))) {
            $0.textContent = TestValue.fresh
            $0.textPreview.draft = nil
        }
    }
}
