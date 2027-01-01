import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

/// Listings saved on the device answer a search only where the server cannot: a term too short to
/// send, or no server to reach. A real server error never falls back to them.
@Suite(.isolatedDependencies)
@MainActor
struct BrowseSavedSearchTests {
    private enum Constants {
        static let deepPhoto = "vacation-plan.pdf"
        static let unopened = "Unopened"
        static let unopenedPath = "Docs/Unopened"
        static let serverError = 500
        static let shortTermOtherCase = "V"
    }

    private let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs, size: 4096)
    private let trips = BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs)
    private let unopened = BrowseFixtures.folder(Constants.unopened, in: TestFolder.docs)
    private let deepPhoto = BrowseFixtures.file(Constants.deepPhoto, in: TestPath.docsTrips)

    private var photoMatch: SearchResultItem {
        SearchResultItem(name: SampleName.vacationJPG, path: TestFolder.docs, kind: SearchResultItem.fileKind)
    }

    private var deepMatch: SearchResultItem {
        SearchResultItem(name: Constants.deepPhoto, path: TestPath.docsTrips, kind: SearchResultItem.fileKind)
    }

    /// `Docs` and `Docs/Trips` saved on the device; `Docs/Unopened` was never opened.
    private func savedListings() -> DirectoryCacheStore {
        let cache = DirectoryCacheStore.inMemory()
        let access = BrowseTestSupport.readOnlyAccess
        cache.write(
            serverURL: BrowseTestSupport.serverURL,
            path: TestFolder.docs,
            result: BrowseResult(items: [photo, trips, unopened], access: access, path: TestFolder.docs),
            etag: nil,
            fetchedAt: MockDate.date
        )
        cache.write(
            serverURL: BrowseTestSupport.serverURL,
            path: TestPath.docsTrips,
            result: BrowseResult(items: [deepPhoto], access: access, path: TestPath.docsTrips),
            etag: nil,
            fetchedAt: MockDate.date
        )
        return cache
    }

    private func docsState() -> BrowseFeature.State {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [photo, trips, unopened])
        state.phase = .loaded
        return state
    }

    private var savedByID: [String: FileItem] {
        Dictionary(uniqueKeysWithValues: [photo, trips, unopened, deepPhoto].map { ($0.id, $0) })
    }

    @Test("A pinned file that a saved listing also shows keeps the listing's size and date")
    func aListingOutranksThePinnedStub() {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: photo.id, isDirectory: false)])

        let items = SavedSearch.savedAndKeptItems(
            under: TestFolder.docs,
            serverURL: BrowseTestSupport.serverURL,
            directoryCacheStore: savedListings(),
            offlineFileStore: offline
        )

        let first = items.first { $0.id == photo.id }
        #expect(first?.size == photo.size)
        #expect(first?.dateModified == photo.dateModified)
    }

    @Test("Saved folders are read below the search's folder, only through folders that were saved, up to both limits")
    func savedFoldersAreReadThroughSavedFoldersOnly() {
        let listings = [
            "": [BrowseFixtures.folder(TestFolder.docs)],
            TestFolder.docs: [trips, unopened, photo],
            TestPath.docsTrips: [deepPhoto],
        ]
        let reads = LockIsolated<[String]>([])
        let read: (String) -> [FileItem]? = { path in
            reads.withValue { $0.append(path) }
            return listings[path]
        }

        let items = SavedSearch.savedItems(under: [TestFolder.docs], folderLimit: 10, itemLimit: 10, read: read)
        #expect(Set(items.map(\.id)) == Set([trips.id, unopened.id, photo.id, deepPhoto.id]))
        #expect(reads.value == [TestFolder.docs, TestPath.docsTrips, Constants.unopenedPath])

        reads.setValue([])
        #expect(SavedSearch.savedItems(under: [""], folderLimit: 2, itemLimit: 10, read: read).count == 4)
        #expect(reads.value == ["", TestFolder.docs])

        // The item limit stops the walk too, keeping only what fits.
        reads.setValue([])
        #expect(SavedSearch.savedItems(under: [TestFolder.docs], folderLimit: 10, itemLimit: 2, read: read)
            .map(\.id) == [
                trips.id,
                unopened.id,
            ])
        #expect(reads.value == [TestFolder.docs])
    }

    @Test("A term too short for the server also finds what saved folders below hold")
    func aShortTermFindsSavedFolders() async {
        let store = BrowseFixtures.store(docsState()) {
            $0.directoryCacheStore = savedListings()
        }

        await store.send(.search(.searchQueryChanged(TestSearch.shortTerm))) {
            $0.search.searchQuery = TestSearch.shortTerm
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = savedByID
            $0.search.searchResults = [photoMatch, deepMatch]
        }
    }

    @Test("A pinned folder's kept listing answers a search when the saved listing cache holds nothing")
    func aShortTermFindsTheListingsKeptWithPinnedFolders() async {
        let access = BrowseTestSupport.readOnlyAccess
        let offline = OfflineFileStore.inMemory()
        offline.saveListing(CachedDirectory(
            path: TestFolder.docs, items: [photo, trips, unopened], access: access, fetchedAt: MockDate.date
        ))
        offline.saveListing(CachedDirectory(
            path: TestPath.docsTrips, items: [deepPhoto], access: access, fetchedAt: MockDate.date
        ))
        let store = BrowseFixtures.store(docsState()) {
            $0.directoryCacheStore = DirectoryCacheStore.inMemory()
            $0.offlineFileStore = offline
        }

        await store.send(.search(.searchQueryChanged(TestSearch.shortTerm))) {
            $0.search.searchQuery = TestSearch.shortTerm
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = savedByID
            $0.search.searchResults = [photoMatch, deepMatch]
        }
    }

    @Test("Offline, the saved folders answer and the footer says the server cannot be reached")
    func offlineTheSavedFoldersAnswer() async {
        let clock = TestClock()
        let store = BrowseFixtures.store(docsState()) {
            $0.continuousClock = clock
            $0.directoryCacheStore = savedListings()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(FilesClientError.offline.userMessage)
        }
        #expect(store.state.isSearchOffline)
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = savedByID
            $0.search.searchResults = [photoMatch, deepMatch]
        }
        #expect(store.state.searchFailureMessage == FilesClientError.offline.userMessage)
    }

    @Test("A real server error never answers from saved folders, even ones already read")
    func aServerErrorNeverAnswersFromSavedFolders() async {
        let clock = TestClock()
        var state = docsState()
        state.search.searchQuery = TestSearch.shortTerm
        state.search.searchSavedItems = savedByID
        state.search.searchResults = [photoMatch, deepMatch]
        let store = BrowseFixtures.store(state) {
            $0.continuousClock = clock
            $0.directoryCacheStore = savedListings()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.server(statusCode: Constants.serverError) }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(L10n.Browse.searchFailed)
        }
        #expect(store.state.searchResults == [photoMatch])
    }

    func countingCache(_ cache: DirectoryCacheStore, reads: LockIsolated<Int>) -> DirectoryCacheStore {
        DirectoryCacheStore(
            read: { serverURL, path in
                reads.withValue { $0 += 1 }
                return cache.read(serverURL: serverURL, path: path)
            },
            lastWrittenAt: cache.lastWrittenAt,
            write: cache.write,
            touch: cache.touch,
            remove: cache.remove,
            clearAll: cache.clearAll,
            totalSizeBytes: cache.totalSizeBytes
        )
    }

    @Test("Saved folders are read once a search, and forgotten when it ends or its folder changes")
    func savedFoldersAreReadOnceAndForgotten() async {
        let reads = LockIsolated(0)
        let cache = savedListings()
        let counting = countingCache(cache, reads: reads)
        let store = BrowseFixtures.store(docsState()) {
            $0.directoryCacheStore = counting
        }

        await store
            .send(.search(.searchQueryChanged(TestSearch.shortTerm))) { $0.search.searchQuery = TestSearch.shortTerm }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = savedByID
            $0.search.searchResults = [photoMatch, deepMatch]
        }
        let readsForOneSearch = reads.value
        await store
            .send(.search(.searchQueryChanged(Constants.shortTermOtherCase))) {
                $0.search.searchQuery = Constants.shortTermOtherCase
            }
        await store.receive(\.search.delegate.inputsWanted)
        await store.receive(\.search.inputsProvided)
        #expect(reads.value == readsForOneSearch)

        // Everywhere reads from the root, which was never saved: nothing below it is known.
        await store.send(.search(.searchScopeChanged(.everywhere))) {
            $0.search.searchScope = .everywhere
            $0.search.searchSavedItems = nil
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoMatch]
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [:]
        }

        await store.send(.search(.searchQueryChanged(""))) { $0.search.searchQuery = "" }
        await store.receiveSearchStart {
            $0.search.searchResults = nil
            $0.search.searchSavedItems = nil
            $0.search.searchScope = .thisFolder
        }
        #expect(reads.value == readsForOneSearch + 1)
    }
}
