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
struct DestinationPickerRecentsTests: DestinationPickerTestHelpers {
    @Test
    func recentsLoadAfterTheFoldersWithBlanksAndRepeatsDropped() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: TestFolder.inbox)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
            $0.filesClient
                .recentDestinations = { _ in [SampleName.documents, "", SampleName.documents, SampleName.media] }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        await store.receive(\.recentsResponse) { $0.recents = [SampleName.documents, SampleName.media] }
        await store.receive(\.locationsResponse)
    }

    @Test
    func aFailedRecentsLoadLeavesTheListEmptyWithoutAnError() async {
        let store = TestStore(
            initialState: DestinationPickerFeature.State(
                serverURL: serverURL,
                items: [file(TestFile.aText, path: TestFolder.inbox)]
            )
        ) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
            $0.filesClient.recentDestinations = { _ in throw FilesClientError.offline }
        }

        await store.send(.onAppear) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        await store.receive(\.recentsResponse)
        await store.receive(\.locationsResponse)
        #expect(store.state.recents.isEmpty)
        #expect(store.state.phase == .loaded)
    }

    @Test
    func tappingARecentDrillsInLikeAFolderAndBackReturns() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.recents = [SampleName.documents]
        finishLoad(&state, folders: [])
        let store = TestStore(initialState: state) {
            DestinationPickerFeature()
        } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, path in BrowseResult(items: [], access: access(), path: path) }
        }

        await store.send(.recentButtonTapped(SampleName.documents)) {
            $0.directoryPath = SampleName.documents
            $0.navigationHistory = [TestFolder.inbox]
            $0.phase = .loading
            $0.currentAccess = nil
        }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        #expect(store.state.showsRecentsSection == false)
    }

    @Test
    func tappingTheFolderAlreadyOnScreenDoesNothing() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.recents = [TestFolder.inbox]
        let store = TestStore(initialState: state) { DestinationPickerFeature() }

        await store.send(.recentButtonTapped(TestFolder.inbox))
        #expect(state.displayedRecents.isEmpty)
    }

    @Test
    func theRecentSectionShowsOnlyOnTheOpeningFolderWithNothingTyped() {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        #expect(!state.showsRecentsSection)

        state.recents = [SampleName.documents]
        #expect(state.showsRecentsSection)

        state.searchQuery = "Do"
        #expect(!state.showsRecentsSection)
        state.searchQuery = ""

        state.navigationHistory = [TestFolder.inbox]
        #expect(!state.showsRecentsSection)
    }

    @Test("Retry after opening without a connection also brings back Recent and Locations")
    func retryLoadsTheShortcutsToo() async {
        var state = DestinationPickerFeature.State(
            serverURL: serverURL,
            items: [file(TestFile.aText, path: TestFolder.inbox)]
        )
        state.phase = .failed(L10n.Browse.destinationPickerLoadFailed)
        let store = TestStore(initialState: state) { DestinationPickerFeature() } withDependencies: {
            $0.filesClient.serverFeatures = { _ in ServerFeatures() }
            $0.filesClient.browse = { _, _ in BrowseResult(items: [], access: access(), path: "") }
            $0.filesClient.recentDestinations = { _ in [SampleName.documents] }
        }

        await store.send(.retryButtonTapped) { $0.phase = .loading }
        await store.receive(\.foldersResponse.success) { finishLoad(&$0, folders: []) }
        await store.receive(\.recentsResponse) { $0.recents = [SampleName.documents] }
        await store.receive(\.locationsResponse)
    }
}
