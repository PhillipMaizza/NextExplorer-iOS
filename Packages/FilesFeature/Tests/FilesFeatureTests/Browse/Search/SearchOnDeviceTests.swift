import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesSupport
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// Search results kept on this device head the list as "On device", the rest follow as "Remote".
/// Offline, what pinned folders kept still answers a search, under "On device".
@Suite(.isolatedDependencies)
@MainActor
struct SearchOnDeviceTests {
    enum Constants {
        static let noMatchTerm = "zzzzzz"
        static let lookalike = "DocsArchive"
        static let keptCopy = URL(fileURLWithPath: "/tmp/kept.jpg")
    }

    struct Entry {
        let id: String
        let isDirectory: Bool
        let hasCopy: Bool
    }

    let photo = BrowseFixtures.file(SampleName.vacationJPG, in: TestFolder.docs)
    let trips = BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs)
    let plan = BrowseFixtures.file(TestFile.vacationPlanPDF, in: TestPath.docsTrips)

    var photoHit: SearchResultItem {
        SearchResultItem(name: SampleName.vacationJPG, path: TestFolder.docs, kind: SearchResultItem.fileKind)
    }

    var tripsHit: SearchResultItem {
        SearchResultItem(name: TestFolder.trips, path: TestFolder.docs, kind: SearchResultItem.directoryKind)
    }

    var planHit: SearchResultItem {
        SearchResultItem(name: TestFile.vacationPlanPDF, path: TestPath.docsTrips, kind: SearchResultItem.fileKind)
    }

    let docsFavorite = Favorite(
        id: "1",
        path: TestFolder.docs,
        label: nil,
        icon: TestValue.folder,
        color: nil,
        position: 0,
        createdAt: MockDate.date,
        updatedAt: MockDate.date
    )

    /// `Docs/Trips` pinned, with its listing kept on the device.
    func pinnedTrips() -> OfflineFileStore {
        let offline = OfflineFileStore.inMemory()
        offline.setPinnedRoots([OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true)])
        offline.saveListing(CachedDirectory(
            path: TestPath.docsTrips,
            items: [plan],
            access: BrowseTestSupport.readOnlyAccess,
            fetchedAt: MockDate.date
        ))
        return offline
    }

    func docsState() -> BrowseFeature.State {
        var state = BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs, items: [photo, trips])
        state.phase = .loaded
        return state
    }

    // MARK: Splitting

    @Test("Results on the device come first, each part in the server's order")
    func sectionsKeepTheServersOrder() {
        let sections = SearchResultSections([photoHit, planHit, tripsHit], onDeviceIDs: [tripsHit.id, planHit.id])

        #expect(sections.onDevice == [planHit, tripsHit])
        #expect(sections.remote == [photoHit])
        #expect(sections.isSplit)
    }

    @Test("With nothing on the device there is one plain list")
    func nothingOnTheDeviceIsOnePlainList() {
        let sections = SearchResultSections([photoHit, planHit], onDeviceIDs: [])

        #expect(sections.onDevice.isEmpty)
        #expect(sections.remote == [photoHit, planHit])
        #expect(!sections.isSplit)
    }

    @Test("Ids left from earlier results split nothing")
    func staleIdsAreIgnored() {
        let sections = SearchResultSections([photoHit], onDeviceIDs: [planHit.id])

        #expect(!sections.isSplit)
        #expect(sections.remote == [photoHit])
    }

    @Test("Everything on the device leaves no Remote part")
    func everythingOnTheDevice() {
        let sections = SearchResultSections([planHit, tripsHit], onDeviceIDs: [planHit.id, tripsHit.id])

        #expect(sections.onDevice == [planHit, tripsHit])
        #expect(sections.remote.isEmpty)
    }

    // MARK: What counts as on the device

    @Test("A pinned item, anything below a pinned folder and a file with a kept copy are on the device")
    func whatCountsAsOnTheDevice() {
        let entries = [
            Entry(id: TestPath.docsTrips, isDirectory: true, hasCopy: false),
            Entry(id: "\(TestPath.docsTrips)/\(TestFile.vacationPlanPDF)", isDirectory: false, hasCopy: false),
            Entry(id: "\(TestFolder.docs)/\(SampleName.vacationJPG)", isDirectory: false, hasCopy: true),
            Entry(id: "\(Constants.lookalike)/\(TestFile.vacationPlanPDF)", isDirectory: false, hasCopy: false),
            Entry(id: "\(TestPath.docsTrips)Old", isDirectory: true, hasCopy: false),
            Entry(id: SampleName.photos, isDirectory: true, hasCopy: true),
        ]

        let result = OfflineAvailability.classify(
            entries,
            roots: [OfflinePinnedRoot(path: TestPath.docsTrips, isDirectory: true)],
            id: \.id,
            isDirectory: \.isDirectory,
            hasCopy: \.hasCopy
        )

        #expect(result.all == [
            TestPath.docsTrips,
            "\(TestPath.docsTrips)/\(TestFile.vacationPlanPDF)",
            "\(TestFolder.docs)/\(SampleName.vacationJPG)",
        ])
        #expect(result.pinned == [TestPath.docsTrips])
    }

    @Test("What was taken off inside a pinned folder, and everything under it, is not on the device")
    func whatWasTakenOffIsNotOnTheDevice() {
        let plan = "\(TestPath.docsTrips)/\(TestFile.vacationPlanPDF)"
        let entries: [(id: String, isDirectory: Bool)] = [(TestPath.docsTrips, true), (plan, false)]

        let result = OfflineAvailability.classify(
            entries,
            roots: [OfflinePinnedRoot(path: TestFolder.docs, isDirectory: true, excludedPaths: [TestPath.docsTrips])],
            id: \.id,
            isDirectory: \.isDirectory,
            hasCopy: { _ in false }
        )

        #expect(result.all.isEmpty)
        #expect(result.pinned.isEmpty)
    }

    // MARK: Browse

    @Test("Online, a result with a kept copy heads the list and the rest are Remote")
    func onlineAKeptCopyIsOnTheDevice() async {
        var state = docsState()
        state.search.searchQuery = TestSearch.term
        state.search.searchResults = [photoHit, planHit]
        let store = BrowseFixtures.store(state) {
            $0.offlineFileStore = .inMemory(localURLs: [photoHit.id: Constants.keptCopy])
        }

        await store.send(.search(.searchOnDeviceInputsChanged))
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.search.searchOnDeviceIDs = [photoHit.id]
        }

        #expect(store.state.searchResultSections.onDevice == [photoHit])
        #expect(store.state.searchResultSections.remote == [planHit])
    }

    @Test("Offline, a file only a pinned folder kept is still found, and is on the device")
    func offlineAPinnedFolderStillAnswersOnTheDevice() async {
        let clock = TestClock()
        let store = BrowseFixtures.store(docsState()) {
            $0.continuousClock = clock
            $0.directoryCacheStore = DirectoryCacheStore.inMemory()
            $0.offlineFileStore = pinnedTrips()
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoHit]
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(FilesClientError.offline.userMessage)
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [plan.id: plan]
            $0.search.searchResults = [photoHit, planHit]
        }
        await store.send(.search(.searchOnDeviceInputsChanged))
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.search.searchOnDeviceIDs = [planHit.id]
        }

        #expect(store.state.searchResultSections.onDevice == [planHit])
        #expect(store.state.searchResultSections.remote == [photoHit])
    }

    @Test("Offline, a pinned file is found with the size it was kept with, and is on the device")
    func offlineAPinnedFileIsFound() async {
        let clock = TestClock()
        let planPath = "\(TestPath.docsTrips)/\(TestFile.vacationPlanPDF)"
        let offline = OfflineFileStore.inMemory(copyMetadata: [
            planPath: OfflineCopyMetadata(dateModified: MockDate.date, size: 4_096),
        ])
        offline.setPinnedRoots([OfflinePinnedRoot(path: planPath, isDirectory: false)])
        let kept = FileItem(
            name: TestFile.vacationPlanPDF,
            path: TestPath.docsTrips,
            dateModified: MockDate.date,
            size: 4_096,
            kind: TestKind.pdf
        )
        let store = BrowseFixtures.store(docsState()) {
            $0.continuousClock = clock
            $0.directoryCacheStore = DirectoryCacheStore.inMemory()
            $0.offlineFileStore = offline
            $0.filesClient.search = { _, _, _, _ in throw FilesClientError.offline }
        }

        await store.send(.search(.searchQueryChanged(TestSearch.term))) {
            $0.search.searchQuery = TestSearch.term
        }
        await store.receiveSearchStart {
            $0.search.searchResults = [photoHit]
            $0.search.searchPhase = .loading
        }
        await clock.advance(by: FilesClient.searchDebounce)
        await store.receive(\.search.searchResultsResponse) {
            $0.search.searchPhase = .failed(FilesClientError.offline.userMessage)
        }
        await store.receive(\.search.searchSavedItemsLoaded) {
            $0.search.searchSavedItems = [kept.id: kept]
            $0.search.searchResults = [photoHit, planHit]
        }
        await store.send(.search(.searchOnDeviceInputsChanged))
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.search.searchOnDeviceIDs = [planHit.id]
        }
    }

    @Test("A folder reached from two starting points is read once")
    func aFolderIsReadOnce() {
        let reads = LockIsolated<[String]>([])
        let listings = [TestFolder.docs: [trips], TestPath.docsTrips: [plan]]

        let items = SavedSearch.savedItems(
            under: [TestFolder.docs, TestPath.docsTrips],
            folderLimit: 10,
            itemLimit: 10
        ) { path in
            reads.withValue { $0.append(path) }
            return listings[path]
        }

        #expect(reads.value == [TestFolder.docs, TestPath.docsTrips])
        #expect(items == [trips, plan])
    }

    @Test("With no results the lookup clears at once and reads nothing")
    func noResultsClearsAtOnce() async {
        var state = docsState()
        state.search.searchOnDeviceIDs = [planHit.id]
        let store = BrowseFixtures.store(state)

        await store.send(.search(.searchOnDeviceInputsChanged)) {
            $0.search.searchOnDeviceIDs = []
        }
    }

    // MARK: Favorites

    @Test("Favorites search puts what pinned folders keep under On device too")
    func favoritesSplitsItsResults() async {
        var state = FavoritesFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.search.searchQuery = TestSearch.term
        state.search.fileSearchResults = [photoHit, planHit]
        let store = TestStore(initialState: state) {
            FavoritesFeature()
        } withDependencies: {
            $0.offlineFileStore = pinnedTrips()
        }

        await store.send(.search(.computeSearchOnDevice))
        await store.receive(\.search.searchOnDeviceComputed) {
            $0.search.searchOnDeviceIDs = [planHit.id]
        }

        #expect(store.state.searchResultSections.onDevice == [planHit])
        #expect(store.state.searchResultSections.remote == [photoHit])
    }
}
