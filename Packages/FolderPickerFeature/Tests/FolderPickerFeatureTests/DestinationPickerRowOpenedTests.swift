import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FolderPickerFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct DestinationPickerRowOpenedTests: DestinationPickerTestHelpers {
    private var documents: FileItem {
        folder(SampleName.documents)
    }

    private var replacedFile: FileItem {
        file(TestFile.aText, path: TestFolder.inbox)
    }

    private var pickedFile: FileItem {
        file(TestFile.bText, path: TestFolder.inbox)
    }

    private func moveState() -> DestinationPickerFeature.State {
        var state = DestinationPickerFeature.State(serverURL: serverURL, items: [replacedFile])
        finishLoad(&state, folders: [documents])
        return state
    }

    private func replaceState() -> DestinationPickerFeature.State {
        var state = DestinationPickerFeature.State(serverURL: serverURL, replacing: replacedFile)
        finishLoad(&state, folders: [documents, pickedFile])
        return state
    }

    @Test("Opening a folder row enters the folder")
    func openingAFolderRowEntersIt() async {
        let store = TestStore(initialState: moveState()) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.browse = { _, path in BrowseResult(items: [], access: access(), path: path) }
        }

        await store.send(.rowOpened(documents.id)) {
            startLoading(&$0, at: documents.id, history: [TestFolder.inbox])
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test("Double clicking a file row while replacing picks it, highlights it and confirms it")
    func doubleClickingAFileRowConfirmsIt() async {
        let store = TestStore(initialState: replaceState()) { DestinationPickerFeature() }

        await store.send(.rowDoubleClicked(pickedFile.id)) {
            $0.selectedFilePath = pickedFile.id
            $0.highlightedRow = pickedFile.id
        }
        await store.receive(.delegate(.confirmed(destination: pickedFile.id)))
    }

    @Test("Opening a file row confirms nothing, as Command Down on a file never did")
    func openingAFileRowDoesNothing() async {
        let store = TestStore(initialState: replaceState()) { DestinationPickerFeature() }

        await store.send(.rowOpened(pickedFile.id))
    }

    @Test("Double clicking a folder row enters the folder")
    func doubleClickingAFolderRowEntersIt() async {
        let store = TestStore(initialState: replaceState()) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.browse = { _, path in BrowseResult(items: [], access: access(), path: path) }
        }

        await store.send(.rowDoubleClicked(documents.id)) {
            startLoading(&$0, at: documents.id, history: [TestFolder.inbox])
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test("Double clicking a file row that cannot be written to confirms nothing")
    func openingAFileRowWithoutWriteAccessConfirmsNothing() async {
        var state = replaceState()
        state.currentAccess = FileAccess(
            canRead: true,
            canWrite: false,
            canUpload: false,
            canDelete: false,
            canShare: false,
            canDownload: true
        )
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.rowDoubleClicked(pickedFile.id)) {
            $0.selectedFilePath = pickedFile.id
            $0.highlightedRow = pickedFile.id
        }
    }

    @Test("Opening a search result row enters the result's folder")
    func openingASearchResultRowEntersIt() async {
        var state = moveState()
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .loaded
        state.searchResults = [summerFolderResult(path: TestFolder.inbox)]
        let result = summerFolderResult(path: TestFolder.inbox)
        let store = TestStore(initialState: state) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.browse = { _, path in BrowseResult(items: [], access: access(), path: path) }
        }

        await store.send(.rowOpened(result.id)) {
            startLoading(&$0, at: result.id, history: [TestFolder.inbox])
            $0.searchQuery = ""
            $0.searchResults = []
            $0.searchPhase = .idle
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
    }

    @Test("Opening an id no row has does nothing", arguments: [false, true])
    func openingAnUnknownRowDoesNothing(isSearching: Bool) async {
        var state = moveState()
        if isSearching {
            state.searchQuery = PickerConstants.searchTerm
            state.searchPhase = .loaded
        }
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.rowOpened(SampleName.photos))
    }

    @Test("Closing the new folder sheet cancels the create that is still running")
    func dismissingTheSheetCancelsTheCreate() async {
        var state = moveState()
        state.directoryPath = SampleName.documents
        let store = TestStore(initialState: state) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.createFolder = { _, _, _ in
                try await suspendUntilCancelled()
                throw CancellationError()
            }
        }

        await store.send(.newFolderButtonTapped) { $0.newFolder = .init() }
        await store.send(.newFolder(.presented(.binding(.set(\.name, TestFolder.archive))))) {
            $0.newFolder?.name = TestFolder.archive
        }
        await store.send(.newFolderConfirmed) { $0.newFolder?.phase = .loading }
        await store.send(.newFolder(.dismiss)) { $0.newFolder = nil }
    }

    @Test("A click highlights a row the reducer does not select")
    func aClickHighlightsAnUnselectedRow() async {
        let store = TestStore(initialState: moveState()) { DestinationPickerFeature() }
        var restoring = DestinationPickerFeature.State(serverURL: serverURL, restoringFrom: TestFolder.inbox)
        finishLoad(&restoring, folders: [documents])
        let restoreStore = TestStore(initialState: restoring) { DestinationPickerFeature() }

        await store.send(.rowSelected(pickedFile.id)) { $0.highlightedRow = pickedFile.id }
        await store.send(.rowSelected(documents.id)) {
            $0.highlightedRow = documents.id
            $0.selectedFolderPath = documents.id
        }
        await restoreStore.send(.rowSelected(documents.id)) { $0.highlightedRow = documents.id }
    }

    @Test("A search result click highlights the result")
    func aSearchResultClickHighlightsIt() async {
        var state = moveState()
        state.searchQuery = PickerConstants.searchTerm
        state.searchPhase = .loaded
        let result = summerFolderResult(path: TestFolder.inbox)
        state.searchResults = [result]
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.rowSelected(result.id)) {
            $0.highlightedRow = result.id
            $0.selectedFolderPath = result.id
        }
    }

    @Test("Editing the search text drops the highlight and the selection with it")
    func editingTheSearchClearsTheHighlight() async {
        var state = moveState()
        state.highlightedRow = pickedFile.id
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.searchQueryChanged(" ")) {
            $0.searchQuery = " "
            $0.highlightedRow = nil
        }
    }

    @Test("Entering another folder drops the highlight, a retry in the same folder keeps it")
    func enteringAFolderClearsTheHighlight() async {
        var state = moveState()
        state.highlightedRow = pickedFile.id
        state.recents = [SampleName.media]
        let documents = documents
        let store = TestStore(initialState: state) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.browse = { _, path in BrowseResult(items: [documents], access: access(), path: path) }
        }

        await store.send(.retryButtonTapped) {
            $0.phase = .loading
            $0.currentAccess = nil
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: [documents]) }
        await store.send(.rowOpened(documents.id)) {
            startLoading(&$0, at: documents.id, history: [TestFolder.inbox])
            $0.highlightedRow = nil
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: [documents]) }
    }

    @Test("Recents and locations keep the phone list while the folders are empty")
    func phoneListKeepsTheShortcuts() {
        var state = moveState()
        state.folders = []
        #expect(state.phoneListDisplay == .noFolders)
        state.recents = [SampleName.documents]
        #expect(state.phoneListDisplay == .folders)
        state.files = [pickedFile]
        state.recents = []
        #expect(state.phoneListDisplay == .noFolders)
        #expect(state.listDisplay == .folders)
    }

    @Test("A server folder that cannot be listed says so")
    func serverFoldersFail() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(serverURL: serverURL, serverFolderStartingAt: "")
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.browseAdminDirectories = { _, _ in throw FilesClientError.offline }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.serverFoldersResponse.failure) {
            $0.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        }
    }

    @Test("A server folder picker lists the server's own folders and confirms the open one")
    func serverFolders() async {
        let media = AdminDirectory(name: "media", path: TestPath.srvMedia)
        let store = TestStore(
            initialState: DestinationPickerFeature.State(serverURL: serverURL, serverFolderStartingAt: "")
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.browseAdminDirectories = { _, path in
                path == nil
                    ? AdminDirectoryListing(current: TestPath.srv, parent: nil, directories: [media])
                    : AdminDirectoryListing(current: TestPath.srvMedia, parent: TestPath.srv, directories: [])
            }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.serverFoldersResponse.success) {
            $0.phase = .loaded
            $0.directoryPath = TestPath.srv
            $0.serverRoot = TestPath.srv
            $0.folders = [FileItem(serverDirectory: media)]
        }
        #expect(store.state.canConfirm)
        await store.send(.folderButtonTapped(FileItem(serverDirectory: media))) {
            $0.navigationHistory = [TestPath.srv]
            $0.directoryPath = TestPath.srvMedia
            $0.phase = .loading
            $0.folders = []
        }
        await store.receive(\.serverFoldersResponse.success) { $0.phase = .loaded }
        #expect(store.state.crumbs.map(\.path) == [TestPath.srv, TestPath.srvMedia])
    }
}
