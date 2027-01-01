import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseFolderSizesFeatureTests {
    private let docs = BrowseFixtures.folder(TestFolder.docs)
    private var listing: BrowseFolderSizesFeature.Listing {
        BrowseFolderSizesFeature.Listing(folderIDs: [docs.id], isLoaded: true)
    }

    private func state(mode: FolderSizeMode = .full) -> BrowseFolderSizesFeature.State {
        var state = BrowseFolderSizesFeature.State(
            serverURL: BrowseTestSupport.serverURL,
            cacheScope: TestID.name(),
            directoryPath: ""
        )
        state.folderSizeMode = mode
        return state
    }

    private func sizes(_ size: FolderSize) -> @Sendable (URL, [String]) async throws -> [String: FolderSize] {
        { _, paths in Dictionary(uniqueKeysWithValues: paths.map { ($0, size) }) }
    }

    private func retry(
        _ store: TestStoreOf<BrowseFolderSizesFeature>,
        clock: TestClock<Duration>,
        after delay: Duration,
        attempt: Int
    ) async {
        await clock.advance(by: delay)
        await store.receive(\.folderSizesDue)
        await store.receive(.delegate(.listingWanted(attempt: attempt)))
        await store.send(.load(attempt: attempt, listing))
        await store.receive(\.folderSizesResponse)
    }

    @Test("A size that never settles is read on each backoff step, then left alone")
    func dirtySizeStopsAfterTheLastBackoff() async {
        let clock = TestClock()
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.continuousClock = clock
            $0.filesClient.folderSizes = sizes(FolderSize(sizeBytes: 3, isIndexed: true, isDirty: true))
        }

        await store.send(.folderSizesDue(attempt: 0))
        await store.receive(.delegate(.listingWanted(attempt: 0)))
        await store.send(.load(attempt: 0, listing))
        await store.receive(\.folderSizesResponse) { $0.folderSizes = [docs.id: 3] }
        await retry(store, clock: clock, after: .seconds(2), attempt: 1)
        await retry(store, clock: clock, after: .seconds(4), attempt: 2)
        await retry(store, clock: clock, after: .seconds(8), attempt: 3)
        await retry(store, clock: clock, after: .seconds(15), attempt: 4)
        await retry(store, clock: clock, after: .seconds(15), attempt: 5)
        await clock.advance(by: .seconds(60))
    }

    @Test("A refused rescan marks the folder and hands the message to the screen")
    func refusedRescanReportsUp() async {
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.refreshFolderSize = { _, _ in
                throw FilesClientError.serverMessage(statusCode: 400, message: TestFailure.excluded)
            }
        }

        await store.send(.refreshRequested(docs.id, listing)) { $0.refreshingFolderSizeIDs = [docs.id] }
        await store.receive(\.folderSizeRefreshResponse) {
            $0.refreshingFolderSizeIDs = []
            $0.refusedFolderSizeRefreshIDs = [docs.id]
        }
        await store.receive(.delegate(.refreshFailed("\(L10n.Error.refreshFailed)\n\(TestFailure.excluded)")))
    }

    @Test("A rescan that fails for another reason reports up without marking the folder")
    func failedRescanReportsUpUnmarked() async {
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.refreshFolderSize = { _, _ in throw FilesClientError.rateLimited }
        }

        await store.send(.refreshRequested(docs.id, listing)) { $0.refreshingFolderSizeIDs = [docs.id] }
        await store.receive(\.folderSizeRefreshResponse) { $0.refreshingFolderSizeIDs = [] }
        await store
            .receive(.delegate(.refreshFailed(FilesClientError.rateLimited.message(titled: L10n.Error.refreshFailed))))
    }

    @Test("A rescan the server took asks the screen for its listing, to read the sizes again")
    func acceptedRescanAsksForTheListing() async {
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.refreshFolderSize = { _, _ in FolderSize(isIndexed: true) }
        }

        await store.send(.refreshRequested(docs.id, listing)) { $0.refreshingFolderSizeIDs = [docs.id] }
        await store.receive(\.folderSizeRefreshResponse)
        await store.receive(.delegate(.listingWanted(attempt: 0)))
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

        await store.send(.refreshRequested(docs.id, listing))
    }

    @Test("A rescan asks nothing with the feature off or for an item that is not a listed folder", arguments: [
        (FolderSizeMode.off, true),
        (.full, false),
    ])
    func rescanRefused(mode: FolderSizeMode, isListed: Bool) async {
        let store = TestStore(initialState: state(mode: mode)) { BrowseFolderSizesFeature() }

        await store.send(.refreshRequested(docs.id, BrowseFolderSizesFeature.Listing(
            folderIDs: isListed ? [docs.id] : [],
            isLoaded: true
        )))
    }

    @Test("A read asks nothing with the feature off, before the listing loads, or with no folders", arguments: [
        (FolderSizeMode.off, true, true),
        (.full, false, true),
        (.full, true, false),
    ])
    func loadAsksNothing(mode: FolderSizeMode, isLoaded: Bool, hasFolders: Bool) async {
        let initial = state(mode: mode)
        let quiet = BrowseFolderSizesFeature.Listing(folderIDs: hasFolders ? [docs.id] : [], isLoaded: isLoaded)
        let store = TestStore(initialState: initial) { BrowseFolderSizesFeature() }

        await store.send(.load(attempt: 0, quiet))
        #expect(!initial.loads(quiet))
        #expect(!initial.acceptsListing(quiet))
    }

    @Test("A sizes read that fails leaves the figures as they were")
    func failedReadKeepsTheFigures() async {
        var initial = state()
        initial.folderSizes = [docs.id: 5]
        let store = TestStore(initialState: initial) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.folderSizes = { _, _ in throw FilesClientError.rateLimited }
        }

        await store.send(.load(attempt: 0, listing))
        await store.receive(.folderSizesFailed)
        #expect(store.state.folderSizes == [docs.id: 5])
    }

    @Test("A loaded listing forgets the refused rescans and reads the sizes again")
    func loadedListingForgetsRefusalsAndReads() async {
        var initial = state()
        initial.refusedFolderSizeRefreshIDs = [docs.id]
        #expect(initial.acceptsListing(listing))
        let store = TestStore(initialState: initial) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.filesClient.folderSizes = sizes(FolderSize(sizeBytes: 7, isIndexed: true))
        }

        await store.send(.listingLoaded(listing)) { $0.refusedFolderSizeRefreshIDs = [] }
        await store.receive(\.folderSizesResponse) { $0.folderSizes = [docs.id: 7] }
    }

    @Test("With the feature off, a loaded listing still forgets the refused rescans")
    func loadedListingWhileOffForgetsRefusals() async {
        var initial = state(mode: .off)
        initial.refusedFolderSizeRefreshIDs = [docs.id]
        #expect(initial.acceptsListing(listing))
        let store = TestStore(initialState: initial) { BrowseFolderSizesFeature() }

        await store.send(.listingLoaded(listing)) { $0.refusedFolderSizeRefreshIDs = [] }
    }

    @Test("The server's mode is kept for later screens and read at once")
    func adoptedModeIsKeptAndRead() async {
        let cache = JSONCacheStore.inMemory()
        let initial = state(mode: .off)
        let store = TestStore(initialState: initial) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.jsonCacheStore = cache
            $0.filesClient.folderSizes = sizes(FolderSize(sizeBytes: 9, isIndexed: true))
        }

        await store.send(.modeAdopted(.shallow, listing)) { $0.folderSizeMode = .shallow }
        await store.receive(\.folderSizesResponse) { $0.folderSizes = [docs.id: 9] }
        let kept = withDependencies { $0.jsonCacheStore = cache } operation: {
            BrowseFolderSizesFeature.State(
                serverURL: BrowseTestSupport.serverURL,
                cacheScope: initial.cacheScope,
                directoryPath: TestFolder.docs
            )
        }
        #expect(kept.folderSizeMode == .shallow)
    }

    @Test("Turning the mode off drops a read that is still running")
    func offDropsTheReadInFlight() async {
        let gate = AsyncGate()
        let store = TestStore(initialState: state()) {
            BrowseFolderSizesFeature()
        } withDependencies: {
            $0.jsonCacheStore = .inMemory()
            $0.filesClient.folderSizes = { _, _ in
                try await gate.wait()
                return [docs.id: FolderSize(sizeBytes: 9, isIndexed: true)]
            }
        }

        await store.send(.load(attempt: 0, listing))
        await store.send(.modeAdopted(.off, listing)) { $0.folderSizeMode = .off }
        gate.open()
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
            $0.filesClient
                .folderSizes = { _, _ in throw FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue) }
        }

        await store.send(.load(attempt: 0, listing))
        await store.receive(\.folderSizesUnavailable) {
            $0.folderSizeMode = .off
            $0.folderSizes = [:]
            $0.excludedFolderSizeIDs = []
            $0.refusedFolderSizeRefreshIDs = []
        }
    }
}
