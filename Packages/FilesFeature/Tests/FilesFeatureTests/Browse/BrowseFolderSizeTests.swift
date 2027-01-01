import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseFolderSizeTests {
    private let docs = BrowseFixtures.folder(TestFolder.docs)
    private let notesFile = BrowseFixtures.file(SampleName.notesText, size: 7)

    private func loadedState(mode: FolderSizeMode = .full) -> BrowseFeature.State {
        var state = BrowseFixtures.loadedState(items: [docs, notesFile])
        state.folderSizing.folderSizeMode = mode
        return state
    }

    @Test("A folder size read asks for the folders only and keeps what the server answers")
    func readsTheSizesOfTheFolders() async {
        let asked = LockIsolated<[String]>([])
        let store = BrowseFixtures.store(loadedState()) {
            $0.filesClient.folderSizes = { _, paths in
                asked.withValue { $0 = paths }
                return Dictionary(uniqueKeysWithValues: paths.map { (
                    $0,
                    FolderSize(sizeBytes: 2048, isIndexed: true)
                ) })
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [docs.id: 2048]
        }

        #expect(asked.value == [docs.id])
    }

    @Test("With the feature off nothing is asked and no figure shows")
    func offAsksNothing() async {
        let store = BrowseFixtures.store(loadedState(mode: .off)) {
            $0.filesClient.folderSizes = { _, _ in
                Issue.record("folder sizes are off")
                return [:]
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        #expect(store.state.folderSizing.folderSizes.isEmpty)
    }

    @Test("A size the server is still working on is read again after a wait, then left alone once settled")
    func dirtySizeIsReadAgainWithBackoff() async {
        let clock = TestClock()
        let calls = LockIsolated(0)
        let store = BrowseFixtures.store(loadedState()) {
            $0.continuousClock = clock
            $0.filesClient.folderSizes = { _, paths in
                let call = calls.withValue { value -> Int in
                    value += 1
                    return value
                }
                return Dictionary(uniqueKeysWithValues: paths.map {
                    ($0, FolderSize(sizeBytes: Int64(call), isIndexed: true, isDirty: call == 1))
                })
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [docs.id: 1]
        }
        await clock.advance(by: BrowseFolderSizesFeature.retryDelays[0])
        await store.receive(\.folderSizes.folderSizesDue)
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [docs.id: 2]
        }
        #expect(calls.value == 2)
    }

    @Test("A folder the indexer has not reached loses any figure it had")
    func unindexedFolderShowsNothing() async {
        var state = loadedState()
        state.folderSizing.folderSizes[docs.id] = 512
        let store = BrowseFixtures.store(state) {
            $0.filesClient.folderSizes = { _, paths in
                Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderSize()) })
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [:]
        }
    }

    @Test("A folder the server leaves out of sizing is remembered, so its rescan is not offered")
    func excludedFolderIsRemembered() async {
        let store = BrowseFixtures.store(loadedState()) {
            $0.filesClient.folderSizes = { _, paths in
                Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderSize(isExcluded: true)) })
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.excludedFolderSizeIDs = [docs.id]
        }
    }

    @Test("A failed sizes request after a rescan stops the refreshing spinner")
    func failedSizesRequestEndsRefreshing() async {
        var state = loadedState()
        state.folderSizing.refreshingFolderSizeIDs = [docs.id]
        let store = BrowseFixtures.store(state) {
            $0.filesClient.folderSizes = { _, _ in throw FilesClientError.server(statusCode: 500) }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesFailed) {
            $0.folderSizing.refreshingFolderSizeIDs = []
        }
    }

    @Test("A refused rescan does not stop the read of another folder's rescan")
    func refusedRescanKeepsTheOthersPolling() async {
        let other = BrowseFixtures.folder(TestFolder.capitalOther)
        var state = loadedState()
        state.items.append(other)
        state.folderSizing.refreshingFolderSizeIDs = [docs.id]
        let store = BrowseFixtures.store(state) {
            $0.filesClient.refreshFolderSize = { _, _ in throw FilesClientError.rateLimited }
        }

        await store.send(.folderSizeRefreshButtonTapped(other.id))
        await store.receive(\.folderSizes.refreshRequested) {
            $0.folderSizing.refreshingFolderSizeIDs = [docs.id, other.id]
        }
        await store.receive(\.folderSizes.folderSizeRefreshResponse) {
            $0.folderSizing.refreshingFolderSizeIDs = [docs.id]
        }
        let message = FilesClientError.rateLimited.message(titled: L10n.Error.refreshFailed)
        await store.receive(.folderSizes(.delegate(.refreshFailed(message)))) {
            $0.fileActionErrorMessage = message
            $0.toast.raise(.warning(message))
        }
    }

    @Test("A copy or move into a folder on screen reads the sizes again")
    func contentsChangedReadsAgain() async {
        let store = BrowseFixtures.store(loadedState()) {
            $0.filesClient.folderSizes = { _, paths in
                Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderSize(sizeBytes: 7, isIndexed: true)) })
            }
        }

        await store.send(.delegate(.directoryContentsChanged))
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [docs.id: 7]
        }
    }

    @Test("A 404 from the sizes route means the server turned the feature off, so it is remembered")
    func missingRouteTurnsTheFeatureOff() async {
        var state = loadedState()
        state.folderSizing.folderSizes[docs.id] = 5
        let store = BrowseFixtures.store(state) {
            $0.filesClient.folderSizes = { _, _ in
                throw FilesClientError.serverMessage(statusCode: 404, message: "off")
            }
        }

        await store.send(.folderSizes(.folderSizesDue(attempt: 0)))
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesUnavailable) {
            $0.folderSizing.folderSizeMode = .off
            $0.folderSizing.folderSizes = [:]
        }
    }

    @Test("Sorting by size orders a folder by its counted size, not zero")
    func sortsFoldersByTheirCountedSize() {
        let big = BrowseFixtures.folder("Big")
        let small = BrowseFixtures.folder("Small")
        let sorted = BrowseFeature.sorted(
            [small, big],
            by: .size,
            direction: .descending,
            folderSizes: [big.id: 900, small.id: 10]
        )
        #expect(sorted.map(\.name) == ["Big", "Small"])
    }

    @Test("A rescan is asked for the folder, then its size is read back")
    func refreshAsksThenReads() async {
        let refreshed = LockIsolated<[String]>([])
        let clock = TestClock()
        let store = BrowseFixtures.store(loadedState()) {
            $0.continuousClock = clock
            $0.filesClient.refreshFolderSize = { _, path in
                refreshed.withValue { $0.append(path) }
                return FolderSize(sizeBytes: 1, isIndexed: true, isDirty: true)
            }
            $0.filesClient.folderSizes = { _, paths in
                Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderSize(sizeBytes: 9, isIndexed: true)) })
            }
        }

        await store.send(.folderSizeRefreshButtonTapped(docs.id))
        await store.receive(\.folderSizes.refreshRequested) {
            $0.folderSizing.refreshingFolderSizeIDs = [docs.id]
        }
        await store.receive(\.folderSizes.folderSizeRefreshResponse)
        await store.receive(\.folderSizes.delegate.listingWanted)
        await store.receive(\.folderSizes.load)
        await store.receive(\.folderSizes.folderSizesResponse) {
            $0.folderSizing.folderSizes = [docs.id: 9]
        }
        // The read repeats on its backoff while the rescan runs, then stops.
        let delays = BrowseFolderSizesFeature.retryDelays
        for (index, delay) in delays.enumerated() {
            await clock.advance(by: delay)
            await store.receive(\.folderSizes.folderSizesDue)
            await store.receive(\.folderSizes.delegate.listingWanted)
            await store.receive(\.folderSizes.load)
            if index == delays.count - 1 {
                await store.receive(\.folderSizes.folderSizesResponse) {
                    $0.folderSizing.refreshingFolderSizeIDs = []
                }
            } else {
                await store.receive(\.folderSizes.folderSizesResponse)
            }
        }
        #expect(refreshed.value == [docs.id])
    }
}

extension BrowseFolderSizeTests {
    @Test("A refused rescan is reported, clears the waiting and is not offered again for that folder")
    func refusedRefreshIsReported() async {
        let store = BrowseFixtures.store(loadedState()) {
            $0.filesClient.refreshFolderSize = { _, _ in
                throw FilesClientError.serverMessage(statusCode: 400, message: TestFailure.excluded)
            }
        }

        await store.send(.folderSizeRefreshButtonTapped(docs.id))
        await store.receive(\.folderSizes.refreshRequested) {
            $0.folderSizing.refreshingFolderSizeIDs = [docs.id]
        }
        await store.receive(\.folderSizes.folderSizeRefreshResponse) {
            $0.folderSizing.refreshingFolderSizeIDs = []
            $0.folderSizing.refusedFolderSizeRefreshIDs = [docs.id]
        }
        let message = "\(L10n.Error.refreshFailed)\n\(TestFailure.excluded)"
        await store.receive(.folderSizes(.delegate(.refreshFailed(message)))) {
            $0.fileActionErrorMessage = message
            $0.toast.raise(.warning(message))
        }
        #expect(!store.state.offersFolderSizeRefresh(docs))
    }

    @Test("A refusal is forgotten when the listing reloads, since one like \"not ready\" passes")
    func refusedRefreshIsOfferedAgainAfterAReload() async {
        var state = loadedState()
        state.folderSizing.refusedFolderSizeRefreshIDs = [docs.id]
        let store = BrowseFixtures.store(state) {
            $0.filesClient.folderSizes = { _, _ in [:] }
        }

        await store.send(.itemsResponse(.success(BrowseResult(
            items: [docs, notesFile],
            access: BrowseTestSupport.fullAccess,
            path: store.state.directoryPath
        ))))
        await store.receive(\.offline.availabilityRequested)
        await store.receive(\.folderSizes.listingLoaded) {
            $0.folderSizing.refusedFolderSizeRefreshIDs = []
        }
        await store.receive(.delegate(.listingAnswered(.ok)))
        await store.receive(\.folderSizes.folderSizesResponse)
        await store.receive(\.offline.offlineAvailabilityComputed)

        #expect(store.state.offersFolderSizeRefresh(docs))
    }

    @Test("A rescan of a file, or with the feature off, is ignored")
    func refreshIgnoredWhenNotAFolderOrOff() async {
        let store = BrowseFixtures.store(loadedState()) {
            $0.filesClient.refreshFolderSize = { _, _ in
                Issue.record("nothing should be asked")
                return FolderSize()
            }
        }
        await store.send(.folderSizeRefreshButtonTapped(notesFile.id))
        await store.receive(\.folderSizes.refreshRequested)

        let off = BrowseFixtures.store(loadedState(mode: .off)) {
            $0.filesClient.refreshFolderSize = { _, _ in
                Issue.record("nothing should be asked")
                return FolderSize()
            }
        }
        await off.send(.folderSizeRefreshButtonTapped(docs.id))
        await off.receive(\.folderSizes.refreshRequested)
    }

    @Test("The server's answer for the mode is kept for the folders pushed later")
    func modeIsRememberedAcrossScreens() async {
        let cache = JSONCacheStore.inMemory()
        let store = TestStore(initialState: withDependencies { $0.jsonCacheStore = cache } operation: {
            BrowseFixtures.state()
        }) {
            BrowseFeature()
        } withDependencies: {
            $0.jsonCacheStore = cache
        }

        await store.send(.serverFeaturesResponse(ServerFeatures(folderSizeMode: .shallow)))
        await store.receive(\.folderSizes.modeAdopted) {
            $0.folderSizing.folderSizeMode = .shallow
        }
        await store.finish()

        let pushed = withDependencies { $0.jsonCacheStore = cache } operation: {
            BrowseFixtures.state(TestFolder.docs, title: TestFolder.docs)
        }
        #expect(pushed.folderSizing.folderSizeMode == .shallow)
    }
}
