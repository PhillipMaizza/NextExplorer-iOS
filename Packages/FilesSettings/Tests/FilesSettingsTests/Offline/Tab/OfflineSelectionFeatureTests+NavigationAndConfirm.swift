import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

extension OfflineSelectionFeatureTests {
    @Test
    func openingAFolderLoadsItAndBackReturnsToTheParent() async {
        let docs = folder(TestFolder.docs)
        let note = file(TestFile.nText, path: TestFolder.docs)
        let browsed = LockIsolated<[String]>([])
        let store = makeStore {
            $0.filesClient.browse = { _, path in
                browsed.withValue { $0.append(path) }
                return listing(path == TestFolder.docs ? [note] : [docs], path: path)
            }
        }

        await store.send(.folderButtonTapped(docs)) {
            $0.navigationHistory = [""]
            $0.directoryPath = TestFolder.docs
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [note]
        }
        await store.send(.backButtonTapped) {
            $0.navigationHistory = []
            $0.directoryPath = ""
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [docs]
            $0.locations = [docs]
        }
        #expect(browsed.value == [TestFolder.docs, ""])
    }

    @Test
    func aSidebarLocationOpensAndBecomesActive() async {
        let docs = folder(TestFolder.docs)
        let other = folder(TestFolder.capitalOther)
        let note = file(TestFile.nText, path: other.id)
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.locations = [docs, other]
        state.directoryPath = TestFolder.docs
        let store = makeStore(state) { $0.filesClient.browse = { _, path in listing([note], path: path) } }

        #expect(store.state.activeLocation == docs.id)
        await store.send(.locationButtonTapped(other.id)) {
            $0.navigationHistory = [TestFolder.docs]
            $0.directoryPath = other.id
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [note]
        }
        #expect(store.state.activeLocation == other.id)
        await store.send(.locationButtonTapped(other.id))
    }

    @Test
    func confirmEmitsTheSelectedRoots() async {
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        let docs = folder(TestFolder.docs)
        state.selection = [docs.id: docs]
        let store = makeStore(state)

        await store.send(.confirmButtonTapped)
        await store.receive(.delegate(.confirmed([docs])))
    }

    @Test
    func confirmWithNothingSelectedDoesNothing() async {
        let store = makeStore()

        await store.send(.confirmButtonTapped)
    }

    @Test
    func loadFailureSurfacesAReadableError() async {
        let store = makeStore { $0.filesClient.browse = { _, _ in throw FilesClientError.server(statusCode: 500) } }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.failure) {
            $0.phase = .failed(L10n.Offline.selectionLoadFailed)
        }
    }

    @Test
    func anExpiredSessionKeepsItsOwnMessage() async {
        let store = makeStore { $0.filesClient.browse = { _, _ in throw FilesClientError.sessionExpired } }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.itemsResponse.failure) {
            $0.phase = .failed(FilesClientError.sessionExpired.userMessage)
        }
    }
}

extension OfflineSelectionFeatureTests {
    @Test("A breadcrumb jumps up to that folder and forgets the folders it skipped over")
    func aBreadcrumbJumpsUpAndDropsTheSkippedHistory() async {
        let note = file(TestFile.nText, path: "A")
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.directoryPath = "A/B/C"
        state.navigationHistory = ["", "A", "A/B"]
        let store = makeStore(state) { $0.filesClient.browse = { _, path in listing([note], path: path) } }

        await store.send(.breadcrumbButtonTapped(path: "A")) {
            $0.navigationHistory = [""]
            $0.directoryPath = "A"
            $0.phase = .loading
        }
        await store.receive(\.itemsResponse.success) {
            $0.phase = .loaded
            $0.items = [note]
        }
    }

    @Test("Tapping the breadcrumb of the folder already open does nothing")
    func theCurrentBreadcrumbDoesNothing() async {
        var state = OfflineSelectionFeature.State(serverURL: serverURL)
        state.directoryPath = "A"
        let store = makeStore(state)

        await store.send(.breadcrumbButtonTapped(path: "A"))
    }
}
