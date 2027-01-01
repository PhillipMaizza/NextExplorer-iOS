import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

extension BrowseTabFeatureTests {
    struct PasteScenario {
        let now = MockDate.date.addingTimeInterval(100)
        let full = BrowseTestSupport.fullAccess
        let misc = FileItem(
            name: "Misc",
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let copy: FileItem
        let transfer = AsyncGate()
        let rootListing = AsyncGate()
        let docsListing = AsyncGate()
        let favoritesCalls = NumberedCalls(capacity: 2)
        let transferred = LockIsolated<[String]>([])

        init() {
            copy = FileItem(
                name: "Misc (2)",
                path: TestFolder.docs,
                dateModified: now,
                size: 0,
                kind: FileItem.directoryKind
            )
        }
    }

    func installPasteFakes(_ deps: inout DependencyValues, _ scenario: PasteScenario) {
        let (misc, copy, full) = (scenario.misc, scenario.copy, scenario.full)
        let (transfer, docsListing, rootListing) = (scenario.transfer, scenario.docsListing, scenario.rootListing)
        let (transferred, favoritesCalls) = (scenario.transferred, scenario.favoritesCalls)
        deps.filesClient.transferItems = { _, items, destination, operation, _ in
            transferred
                .withValue { $0.append("\(items.map(\.id).joined(separator: ",")) \(destination) \(operation)") }
            try await transfer.wait()
            return TransferResult(destination: destination, items: [.init(from: "Docs/Misc", to: "Docs/Misc (2)")])
        }
        deps.filesClient.browse = { _, path in
            if path == TestFolder.docs {
                try await docsListing.wait()
                return BrowseResult(items: [misc, copy], access: full, path: path)
            }
            try await rootListing.wait()
            return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
        }
        deps.filesClient.favorites = { _ in
            try await favoritesCalls.park()
            return []
        }
        deps.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
    }

    func sendPaste(_ store: TestStoreOf<BrowseTabFeature>, id: StackElementID, scenario: PasteScenario) async {
        let misc = scenario.misc
        await store.send(.path(.element(id: id, action: .pasteButtonTapped(keepItemsAfterCopy: false))))
        await store.receive(\.path[id: id].transfer.run) {
            $0.path[id: id]?.isPerformingFileAction = true
            $0.path[id: id]?.transfer.phase = .running(BrowseFeature.TransferRetry(
                items: [misc], destination: TestFolder.docs, operation: .copy, shouldClearClipboard: true,
                resolution: .keepBoth, itemsToReplace: []
            ), progress: 0)
        }
    }

    func receivePasteTransfer(
        _ store: TestStoreOf<BrowseTabFeature>,
        id: StackElementID,
        scenario: PasteScenario
    ) async {
        let (misc, copy) = (scenario.misc, scenario.copy)
        let transfer = scenario.transfer
        transfer.open()
        await store.receive(\.path[id: id].transfer.transferResponse.success) {
            $0.path[id: id]?.isPerformingFileAction = false
            $0.path[id: id]?.transfer.phase = .idle
            $0.path[id: id]?.$clipboard.withLock { $0 = nil }
            $0.path[id: id]?.$undoStack.withLock { $0 = [FileUndoEntry(.created([copy]))] }
        }
        await store.receive(\.path[id: id].transfer.delegate.transferred) {
            $0.path[id: id]?.transfer.transferSuccessMessage = BrowseFixtures
                .onScreenTransferMessage(L10n.Browse.transferCopied(1))
            if let toast = BrowseFixtures.onScreenTransferToast(L10n.Browse.transferCopied(1)) {
                $0.path[id: id]?.toast.raise(toast)
            }
            $0.path[id: id]?.items = [misc, copy]
            $0.path[id: id]?.selectedItemIDs = [copy.id]
            $0.path[id: id]?.scrollTargetID = copy.id
            $0.path[id: id]?.awaitedArrivalIDs = ["Docs/Misc (2)"]
            $0.path[id: id]?.arrivalChecksLeft = 3
        }
        await store.receive(.path(.element(id: id, action: .delegate(.directoryContentsChanged))))
        await store.receive(.path(.element(id: id, action: .delegate(.contentsChanged(.everything)))))
    }

    func receivePasteRefresh(
        _ store: TestStoreOf<BrowseTabFeature>,
        id: StackElementID,
        scenario: PasteScenario
    ) async throws {
        let (rootListing, docsListing, favoritesCalls) = (
            scenario.rootListing,
            scenario.docsListing,
            scenario.favoritesCalls
        )
        await store.receive(\.pathStackRefreshRequested)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await store.receive(\.path[id: id].refreshButtonTapped) {
            $0.path[id: id]?.phase = .loading
        }
        rootListing.open()
        await store.receive(\.root.itemsResponse.success) {
            $0.root.phase = .loaded
            $0.root.access = readOnlyAccess
        }
        await store.receive(\.root.offline.availabilityRequested)
        await store.receive(.root(.delegate(.listingAnswered(.ok))))
        try await favoritesCalls.arrival(0)
        favoritesCalls.release(0)
        await store.receive(\.root.favoritesResponse) {
            $0.root.hasLoadedFavorites = true
        }
        docsListing.open()
        await store.receive(\.path[id: id].itemsResponse.success) {
            $0.path[id: id]?.phase = .loaded
            $0.path[id: id]?.awaitedArrivalIDs = []
            $0.path[id: id]?.arrivalChecksLeft = 0
        }
        await store.receive(\.path[id: id].offline.availabilityRequested)
        await store.receive(.path(.element(id: id, action: .delegate(.listingAnswered(.ok)))))
        await store.receive(\.path[id: id].offline.offlineAvailabilityComputed)
        try await favoritesCalls.arrival(1)
        favoritesCalls.release(1)
        await store.receive(\.path[id: id].favoritesResponse) {
            $0.path[id: id]?.hasLoadedFavorites = true
        }
    }

    @Test("Pasting a folder into its own folder shows the copy at once, and the refresh that follows confirms it")
    func pastingAFolderIntoItsOwnFolderShowsTheCopyWithoutARefresh() async throws {
        let scenario = PasteScenario()
        var docs = screen(TestFolder.docs)
        docs.items = [scenario.misc]
        docs.phase = .loaded
        docs.access = scenario.full
        docs.$clipboard.withLock { $0 = FileClipboard(items: [scenario.misc], operation: .copy) }
        var state = makeState()
        state.path.append(docs)
        let id = state.path.ids[0]
        let store = makeStore(state) {
            $0.date = .constant(scenario.now)
            installPasteFakes(&$0, scenario)
        }

        await sendPaste(store, id: id, scenario: scenario)
        await receivePasteTransfer(store, id: id, scenario: scenario)
        try await receivePasteRefresh(store, id: id, scenario: scenario)

        #expect(scenario.transferred.value == ["Docs/Misc Docs copy"])
    }

    @Test("Syncing refreshes only the root when no folder is pushed")
    func pathStackRefreshRequestedRefreshesOnlyTheRootWhenNoFolderIsPushed() async {
        let listing = AsyncGate()
        let store = makeStore { $0.holdFolderListings(["": listing]) }

        await store.send(.pathStackRefreshRequested)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await finishRootLoad(store, listing: listing)
    }

    @Test("Syncing refreshes the root and every pushed subfolder")
    func pathStackRefreshRequestedRefreshesTheRootAndEveryPushedSubfolder() async {
        let state = makeState(pushing: [SampleName.photos, "Photos/Old"])
        let ids = state.path.ids
        let gates = ["": AsyncGate(), SampleName.photos: AsyncGate(), "Photos/Old": AsyncGate()]
        let store = makeStore(state) { $0.holdFolderListings(gates) }

        await store.send(.pathStackRefreshRequested)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await store.receive(\.path[id: ids[0]].refreshButtonTapped) {
            $0.path[id: ids[0]]?.phase = .loading
        }
        await store.receive(\.path[id: ids[1]].refreshButtonTapped) {
            $0.path[id: ids[1]]?.phase = .loading
        }
        await finishRootLoad(store, listing: gates[""] ?? AsyncGate())
        await finishPathLoad(store, id: ids[0], listing: gates[SampleName.photos] ?? AsyncGate())
        await finishPathLoad(store, id: ids[1], listing: gates["Photos/Old"] ?? AsyncGate())
    }

    @Test("A root refresh that starts after a pushed folder's leaves that folder's listing running")
    func rootRefreshLeavesAPushedListingRunning() async throws {
        let state = makeState(pushing: [SampleName.photos])
        let id = state.path.ids[0]
        let listings = NumberedCalls(capacity: 2)
        let store = makeStore(state) {
            $0.filesClient.browse = { _, path in
                try await listings.park()
                return BrowseResult(items: [], access: BrowseTestSupport.readOnlyAccess, path: path)
            }
            $0.filesClient.favorites = { _ in [] }
            $0.filesClient.serverFeatures = { _ in throw FilesClientError.offline }
        }

        await store.send(.path(.element(id: id, action: .refreshButtonTapped))) {
            $0.path[id: id]?.phase = .loading
        }
        try await listings.arrival(0)
        await store.send(.root(.refreshButtonTapped)) {
            $0.root.phase = .loading
        }
        try await listings.arrival(1)
        listings.release(0)
        await store.receive(\.path[id: id].itemsResponse.success) {
            $0.path[id: id]?.phase = .loaded
            $0.path[id: id]?.access = readOnlyAccess
        }
        await store.receive(\.path[id: id].offline.availabilityRequested)
        await store.receive(.path(.element(id: id, action: .delegate(.listingAnswered(.ok)))))
        await store.receive(\.path[id: id].favoritesResponse) {
            $0.path[id: id]?.hasLoadedFavorites = true
        }
        listings.release(1)
        await store.receive(\.root.itemsResponse.success) {
            $0.root.phase = .loaded
            $0.root.access = readOnlyAccess
        }
        await store.receive(\.root.offline.availabilityRequested)
        await store.receive(.root(.delegate(.listingAnswered(.ok))))
        await store.receive(\.root.favoritesResponse) {
            $0.root.hasLoadedFavorites = true
        }
    }

    @Test("A change reported by a pushed screen resyncs the whole stack")
    func directoryContentsChangedFromAPushedScreenReSyncsTheWholeStack() async {
        let state = makeState(pushing: [SampleName.photos])
        let id = state.path.ids[0]
        let gates = ["": AsyncGate(), SampleName.photos: AsyncGate()]
        let store = makeStore(state) { $0.holdFolderListings(gates) }

        await store.send(.path(.element(id: id, action: .delegate(.directoryContentsChanged))))
        await store.receive(\.pathStackRefreshRequested)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await store.receive(\.path[id: id].refreshButtonTapped) {
            $0.path[id: id]?.phase = .loading
        }
        await finishRootLoad(store, listing: gates[""] ?? AsyncGate())
        await finishPathLoad(store, id: id, listing: gates[SampleName.photos] ?? AsyncGate())
    }

    @Test("A change reported by the root resyncs the whole stack")
    func directoryContentsChangedFromTheRootReSyncsTheWholeStack() async {
        let state = makeState(pushing: [SampleName.photos])
        let id = state.path.ids[0]
        let gates = ["": AsyncGate(), SampleName.photos: AsyncGate()]
        let store = makeStore(state) { $0.holdFolderListings(gates) }

        await store.send(.root(.delegate(.directoryContentsChanged)))
        await store.receive(\.pathStackRefreshRequested)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await store.receive(\.path[id: id].refreshButtonTapped) {
            $0.path[id: id]?.phase = .loading
        }
        await finishRootLoad(store, listing: gates[""] ?? AsyncGate())
        await finishPathLoad(store, id: id, listing: gates[SampleName.photos] ?? AsyncGate())
    }

    @Test("Refreshing one path reloads only the screen showing it, and the empty path is the root")
    func refreshDirectoryReloadsOnlyTheScreensShowingThatPath() async {
        let state = makeState(pushing: [SampleName.photos, TestFolder.docs])
        let ids = state.path.ids
        let gates = ["": AsyncGate(), SampleName.photos: AsyncGate()]
        let store = makeStore(state) { $0.holdFolderListings(gates) }

        await store.send(.refreshDirectory(path: SampleName.photos))
        await store.receive(\.path[id: ids[0]].refreshButtonTapped) {
            $0.path[id: ids[0]]?.phase = .loading
        }
        await finishPathLoad(store, id: ids[0], listing: gates[SampleName.photos] ?? AsyncGate())
        await store.send(.refreshDirectory(path: ""))
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await finishRootLoad(store, listing: gates[""] ?? AsyncGate())
        await store.send(.refreshDirectory(path: "Nowhere"))
    }

    @Test("Refresh reloads the root when nothing is pushed")
    func refreshVisibleFolderRefreshesTheRootWhenNothingIsPushed() async {
        let listing = AsyncGate()
        let store = makeStore { $0.holdFolderListings(["": listing]) }

        await store.send(.refreshVisibleFolder)
        await store.receive(\.root.refreshButtonTapped) {
            $0.root.phase = .loading
        }
        await finishRootLoad(store, listing: listing)
    }
}
