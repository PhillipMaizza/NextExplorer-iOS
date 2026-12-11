import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseFolderSizesFeatureTests {
    private let docs = BrowseFixtures.folder(TestFolder.docs)

    private func state(mode: FolderSizeMode = .full) -> BrowseFolderSizesFeature.State {
        BrowseFolderSizesFeature.State(
            folderSizeMode: mode,
            serverURL: BrowseTestSupport.serverURL,
            cacheScope: TestID.name(),
            directoryPath: "",
            items: [docs],
            phase: .loaded
        )
    }

    @Test("A size that never settles is read on each backoff step, then left alone")
    func dirtySizeStopsAfterTheLastBackoff() async {
        let clock = TestClock()
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.folderSizes = { _, paths in
                let settling = FolderSize(sizeBytes: 3, isIndexed: true, isDirty: true)
                return Dictionary(uniqueKeysWithValues: paths.map { ($0, settling) })
            }
        }

        await store.send(.folderSizesDue(attempt: 0))
        await store.receive(\.folderSizesResponse) { $0.folderSizes = [docs.id: 3] }
        await clock.advance(by: .seconds(2))
        await store.receive(\.folderSizesDue)
        await store.receive(\.folderSizesResponse)
        await clock.advance(by: .seconds(4))
        await store.receive(\.folderSizesDue)
        await store.receive(\.folderSizesResponse)
        await clock.advance(by: .seconds(8))
        await store.receive(\.folderSizesDue)
        await store.receive(\.folderSizesResponse)
        await clock.advance(by: .seconds(15))
        await store.receive(\.folderSizesDue)
        await store.receive(\.folderSizesResponse)
        await clock.advance(by: .seconds(15))
        await store.receive(\.folderSizesDue)
        await store.receive(\.folderSizesResponse)
        await clock.advance(by: .seconds(60))
    }

    @Test("A refused rescan marks the folder and hands the message to the screen")
    func refusedRescanReportsUp() async {
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.refreshFolderSize = { _, _ in
                throw FilesClientError.serverMessage(statusCode: 400, message: "Excluded.")
            }
        }

        await store.send(.folderSizeRefreshTapped(docs.id)) { $0.refreshingFolderSizeIDs = [docs.id] }
        await store.receive(\.folderSizeRefreshResponse) {
            $0.refreshingFolderSizeIDs = []
            $0.refusedFolderSizeRefreshIDs = [docs.id]
        }
        await store.receive(.delegate(.refreshFailed("Excluded.")))
    }

    @Test("A second rescan tap while one runs asks nothing")
    func secondRescanTapIsIgnored() async {
        var initial = state()
        initial.refreshingFolderSizeIDs = [docs.id]
        let store = TestStore(initialState: initial) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.refreshFolderSize = { _, _ in
                Issue.record("a rescan is already running")
                return FolderSize()
            }
        }

        await store.send(.folderSizeRefreshTapped(docs.id))
    }

    @Test("A missing sizes route turns the mode off and drops every figure and mark")
    func missingRouteClearsEverything() async {
        var initial = state()
        initial.folderSizes = [docs.id: 5]
        initial.excludedFolderSizeIDs = [docs.id]
        initial.refusedFolderSizeRefreshIDs = [docs.id]
        let store = TestStore(initialState: initial) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.jsonCacheStore = .inMemory()
        }

        await store.send(.folderSizesUnavailable) {
            $0.folderSizeMode = .off
            $0.folderSizes = [:]
            $0.excludedFolderSizeIDs = []
            $0.refusedFolderSizeRefreshIDs = []
        }
    }
}
