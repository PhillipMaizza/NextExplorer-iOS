import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// Rename, new folder and new file. Their success answers write the shared undo stack, so the fakes
/// hold their answer until the test has asserted the send that started them.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseFileOperationsTests {
    private let original = BrowseFixtures.file(SampleName.vacationJPG)
    private let renamed = BrowseFixtures.file(SampleName.beachJPG)

    private func renamingState(previewing: Bool = false) -> BrowseFeature.State {
        var state = BrowseFixtures.state(items: [original])
        state.renameSheetItem = original
        if previewing {
            state.preview.previewItem = original
        }
        return state
    }

    // MARK: Rename

    @Test(
        "Confirming a blank or unchanged name closes the rename sheet without calling the server",
        arguments: [TestValue.blank, SampleName.vacationJPG]
    )
    func renameConfirmedWithNothingNewClearsTheSheetWithoutCallingTheServer(_ name: String) async {
        // No filesClient override: a rename request fails the test as unimplemented.
        let store = BrowseFixtures.store(renamingState())

        await store.send(.renameConfirmed(name)) {
            $0.renameSheetItem = nil
        }
    }

    @Test("Renaming replaces the item in place, sends the new name, and records an undo entry")
    func renameConfirmedReplacesTheRenamedItemInPlace() async {
        let gate = AsyncGate()
        let requested = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(renamingState()) {
            $0.filesClient.renameItem = { _, item, name in
                requested.withValue { $0.append("\(item.id) to \(name)") }
                try await gate.wait()
                return renamed
            }
        }

        await store.send(.renameConfirmed(SampleName.beachJPG)) {
            $0.isPerformingFileAction = true
        }
        gate.open()
        await store.receive(\.renameResponse.success) {
            $0.isPerformingFileAction = false
            $0.renameSheetItem = nil
            $0.items = [renamed]
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.renamed(renamed, previousName: SampleName.vacationJPG))) }
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
        #expect(requested.value == ["vacation.jpg to beach.jpg"])
    }

    @Test("A failed rename shows a readable message, leaves the item as it was and ends the Mac's in place rename")
    func renameConfirmedFailureSurfacesAReadableErrorMessageAndLeavesTheItemUnchanged() async {
        let store = BrowseFixtures.store(renamingState()) {
            $0.filesClient.renameItem = { _, _, _ in throw FilesClientError.server(statusCode: 409) }
        }

        await store.send(.renameConfirmed("taken.jpg")) {
            $0.isPerformingFileAction = true
        }
        await store.receive(\.renameResponse.failure) {
            $0.isPerformingFileAction = false
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 409).userMessage
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 409).userMessage))
            #if os(macOS)
                $0.renameSheetItem = nil
            #endif
        }
    }

    @Test("Renaming the item being previewed points the cover at the renamed item without dismissing it")
    func renameConfirmedWhilePreviewingRepointsTheCoverAtTheRenamedItemWithoutDismissing() async {
        let gate = AsyncGate()
        let store = BrowseFixtures.store(renamingState(previewing: true)) {
            $0.filesClient.renameItem = { _, _, _ in
                try await gate.wait()
                return renamed
            }
        }

        await store.send(.renameConfirmed(SampleName.beachJPG)) {
            $0.isPerformingFileAction = true
        }
        gate.open()
        await store.receive(\.renameResponse.success) {
            $0.isPerformingFileAction = false
            $0.renameSheetItem = nil
            $0.items = [renamed]
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.renamed(renamed, previousName: SampleName.vacationJPG))) }
        }
        await store.receive(\.preview.itemRenamed) {
            $0.preview.previewItem = renamed
        }
        await store.receive(\.delegate.contentsChanged)
        await store.receive(.delegate(.renamed))
    }

    // MARK: New folder

    @Test("Confirming a blank folder name closes the sheet without calling the server")
    func newFolderConfirmedWithABlankNameClosesTheSheetWithoutCallingTheServer() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFolder
        let store = BrowseFixtures.store(state)

        await store.send(.newFolderConfirmed(TestValue.blank))
        await store.receive(\.newItem.createFolder) {
            $0.newItem.nameSheet = nil
        }
    }

    @Test("A new try forgets why the last name was refused, so the same reason can show again")
    func aNewTryForgetsTheLastRefusal() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFolder
        state.fileActionErrorMessage = L10n.Error.timedOut
        let store = BrowseFixtures.store(state)

        await store.send(.newFolderConfirmed(TestValue.blank)) {
            $0.fileActionErrorMessage = nil
        }
        await store.receive(\.newItem.createFolder) {
            $0.newItem.nameSheet = nil
        }
    }

    @Test("A created folder is appended to the listing, written through to the cache, and recorded for undo")
    func newFolderConfirmedAppendsTheCreatedFolderOnSuccess() async {
        let existing = BrowseFixtures.file(TestFile.oldText, in: TestFolder.docs)
        let created = BrowseFixtures.folder(TestFolder.reports, in: TestFolder.docs)
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [existing])
        state.newItem.nameSheet = .newFolder
        let gate = AsyncGate()
        let requested = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(state) {
            $0.filesClient.createFolder = { _, path, name in
                requested.withValue { $0.append("\(path)/\(name)") }
                try await gate.wait()
                return created
            }
        }

        await store.send(.newFolderConfirmed("  Reports  "))
        await store.receive(\.newItem.createFolder) {
            $0.isPerformingFileAction = true
            $0.newItem.isCreating = true
        }
        gate.open()
        await store.receive(\.newItem.newFolderResponse.success) {
            $0.isPerformingFileAction = false
            $0.newItem.isCreating = false
            $0.newItem.nameSheet = nil
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.madeNew(created))) }
        }
        await store.receive(\.newItem.delegate.created) {
            $0.items = [existing, created]
            $0.selectedItemIDs = [created.id]
            $0.scrollTargetID = created.id
            $0.createdFolderIDs = [created.id]
        }
        await store.receive(\.delegate.contentsChanged)
        #expect(requested.value == [TestPath.docsReports])
    }

    @Test("A failed folder creation shows a readable message and keeps the sheet open for another try")
    func newFolderConfirmedFailureSurfacesAReadableErrorMessage() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFolder
        let store = BrowseFixtures.store(state) {
            $0.filesClient.createFolder = { _, _, _ in throw FilesClientError.server(statusCode: 403) }
        }

        await store.send(.newFolderConfirmed(TestFolder.reports))
        await store.receive(\.newItem.createFolder) {
            $0.isPerformingFileAction = true
            $0.newItem.isCreating = true
        }
        await store.receive(\.newItem.newFolderResponse.failure) {
            $0.isPerformingFileAction = false
            $0.newItem.isCreating = false
        }
        await store.receive(\.newItem.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.server(statusCode: 403).userMessage
            $0.toast.raise(.warning(FilesClientError.server(statusCode: 403).userMessage))
        }
    }

    @Test("An in place change writes the corrected listing through to the cache, with no etag")
    func anInPlaceMutationWritesTheCorrectedListingThroughToTheCache() async {
        let cache = DirectoryCacheStore.inMemory()
        let existing = BrowseFixtures.file(TestFile.capitalOldText, in: TestFolder.docs)
        let newFolder = BrowseFixtures.folder(TestFolder.reports, in: TestFolder.docs)
        let state = BrowseFixtures.state(
            TestFolder.docs,
            title: TestFolder.docs,
            items: [existing],
            access: BrowseTestSupport.fullAccess
        )
        let store = BrowseFixtures.store(state) { $0.directoryCacheStore = cache }

        // A create edits this folder in place; the cache must now hold the new listing so an offline
        // revisit shows the folder, not the state before the create.
        await store.send(.newItem(.newFolderResponse(.success(newFolder)))) {
            $0.$undoStack.withLock { $0.record(FileUndoEntry(.madeNew(newFolder))) }
        }
        await store.receive(\.newItem.delegate.created) {
            $0.items = [existing, newFolder]
            $0.selectedItemIDs = [newFolder.id]
            $0.scrollTargetID = newFolder.id
            $0.createdFolderIDs = [newFolder.id]
        }
        await store.receive(\.delegate.contentsChanged)

        let cached = cache.read(serverURL: BrowseTestSupport.serverURL, path: TestFolder.docs)
        #expect(cached?.items == [existing, newFolder])
        #expect(cached?.access == BrowseTestSupport.fullAccess)
        #expect(cached?.fetchedAt == MockDate.date)
        #expect(cached?.etag == nil, "etag must be nil so the next online browse revalidates cleanly")
    }

    @Test("A folder just made opens on its empty state, with no loading skeleton")
    func aFolderJustMadeOpensKnownEmpty() {
        let folder = BrowseFixtures.folder(TestFolder.reports, in: TestFolder.docs)
        var opener = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        opener.createdFolderIDs = [folder.id]
        let screen = BrowseNavigation.screen(for: folder, serverURL: BrowseTestSupport.serverURL, openedFrom: opener)
        #expect(screen.isListingKnown)
        #expect(!BrowseNavigation.screen(for: folder, serverURL: BrowseTestSupport.serverURL).isListingKnown)
    }

    @Test("Opening a folder saved as empty shows the empty state at once, not the loading skeleton")
    func anEmptySavedListingIsKnownBeforeTheFetchAnswers() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.phase = .loading
        let store = BrowseFixtures.store(state)
        await store.send(.cachedListingPainted(CachedDirectory(
            path: TestFolder.docs,
            items: [],
            access: BrowseTestSupport.fullAccess,
            fetchedAt: MockDate.date,
            etag: nil
        ))) {
            $0.access = BrowseTestSupport.fullAccess
            $0.isShowingCachePaint = true
        }
        #expect(store.state.isListingKnown)
    }

    // MARK: New file

    @Test("Opening the new file sheet loads the server's extra editable types, and cancelling closes it")
    func newFileTappedPresentsTheSheetAndLoadsTheServersExtraFileTypes() async {
        let store = BrowseFixtures.store(BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)) {
            $0.filesClient.serverFeatures = { _ in ServerFeatures(editorExtensions: ["sql"]) }
        }

        await store.send(.newFileButtonTapped)
        await store.receive(\.newItem.newFileSheetRequested) {
            $0.newItem.nameSheet = .newFile
        }
        await store.receive(\.newItem.newFileExtensionsLoaded) {
            $0.newItem.newFileServerExtensions = ["sql"]
        }
        await store.send(.newItem(.newFileCancelled)) {
            $0.newItem.nameSheet = nil
        }
    }

    @Test("New file and new folder do nothing where the folder refuses them")
    func newFileAndNewFolderDoNothingWhereTheFolderRefusesThem() async {
        // An upload only share: uploads allowed, new files and folders refused.
        let access = FileAccess(
            canRead: true, canWrite: false, canUpload: true, canDelete: false, canShare: false, canDownload: false,
            canCreateFolder: false, canCreateFile: false
        )
        let store = BrowseFixtures.store(BrowseFixtures.state("Shared/Drop", title: "Drop", access: access))

        await store.send(.newFileButtonTapped)
        await store.send(.newFolderButtonTapped)
    }

    @Test(
        "A file name the editor cannot open is refused without calling the server",
        arguments: [TestFile.photo, TestFile.makefile]
    )
    func newFileConfirmedRefusesAFileTheEditorCannotOpen(_ name: String) async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFile
        let store = BrowseFixtures.store(state)

        await store.send(.newFileConfirmed(name))
        await store.receive(\.newItem.createFile)
    }

    @Test("A failed file creation shows a readable message and keeps the sheet open")
    func newFileFailureKeepsTheSheetOpenWithAReadableError() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.newItem.nameSheet = .newFile
        let store = BrowseFixtures.store(state) {
            $0.filesClient.createFile = { _, _, _ in throw FilesClientError.forbidden(message: nil) }
        }

        await store.send(.newFileConfirmed(SampleName.notesMarkdown))
        await store.receive(\.newItem.createFile) {
            $0.isPerformingFileAction = true
            $0.newItem.isCreating = true
        }
        await store.receive(\.newItem.newFileResponse.failure) {
            $0.isPerformingFileAction = false
            $0.newItem.isCreating = false
        }
        await store.receive(\.newItem.delegate.failed) {
            $0.fileActionErrorMessage = FilesClientError.forbidden(message: nil).userMessage
            $0.toast.raise(.warning(FilesClientError.forbidden(message: nil).userMessage))
        }
    }

    @Test("New Folder and New File wait while any file action runs")
    func newItemsWaitForRunningWork() async {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        state.inFlight = .fileAction
        let store = BrowseFixtures.store(state)

        await store.send(.newFolderConfirmed(TestFolder.reports))
        await store.receive(\.newItem.createFolder)
        await store.send(.newFileConfirmed(SampleName.notesText))
        await store.receive(\.newItem.createFile)
    }
}
