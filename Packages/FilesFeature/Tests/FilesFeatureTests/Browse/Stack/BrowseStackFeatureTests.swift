import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseStackFeatureTests {
    private let serverURL = BrowseTestSupport.serverURL

    private func screen(_ path: String, _ title: String, keptOffline: Bool = false) -> BrowseFeature.State {
        var screen = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title)
        screen.isKeptOffline = keptOffline
        return screen
    }

    private func makeStore(
        origin: BrowseStackFeature.Origin,
        screens: [BrowseFeature.State] = [],
        forward: [BrowseFeature.State] = [],
        serverURL: URL? = BrowseTestSupport.serverURL
    ) -> TestStoreOf<BrowseStackFeature> {
        var state = BrowseStackFeature.State(serverURL: serverURL, origin: origin)
        screens.forEach { state.path.append($0) }
        state.forwardStack = forward
        return TestStore(initialState: state) { BrowseStackFeature() }
    }

    @Test("A pushed folder opens on top and drops what Forward could reopen")
    func aPushedFolderOpensOnTop() async {
        let left = screen("Left", "Left")
        let store = makeStore(origin: .favorites, forward: [left])

        await store.send(.folderPushed(path: TestFolder.docs, title: TestFolder.docs)) {
            $0.forwardStack = []
            $0.path[id: 0] = screen(TestFolder.docs, TestFolder.docs)
        }
    }

    @Test("Without a server nothing is pushed, revealed or jumped to", arguments: [
        BrowseStackFeature.Action.folderPushed(path: TestFolder.docs, title: TestFolder.docs),
        .folderPushedAndRevealed(path: TestFolder.docs, title: TestFolder.docs, itemID: TestPath.docsAText),
        .folderRevealed(path: TestFolder.docs, title: TestFolder.docs, itemID: TestPath.docsAText),
        .folderJumped(path: TestFolder.docs, title: TestFolder.docs),
        .goToEnclosingFolder,
    ])
    func withoutAServerNothingHappens(action: BrowseStackFeature.Action) async {
        let store = makeStore(origin: .favorites, serverURL: nil)

        await store.send(action)
    }

    @Test("A folder pushed with an item to show opens it with the item selected")
    func aPushedFolderRevealsTheItem() async {
        let store = makeStore(origin: .favorites)

        await store.send(.folderPushedAndRevealed(
            path: TestFolder.docs,
            title: TestFolder.docs,
            itemID: TestPath.docsAText
        )) {
            var opened = screen(TestFolder.docs, TestFolder.docs)
            opened.reveal = .select(TestPath.docsAText)
            $0.path[id: 0] = opened
        }
    }

    @Test("Revealing a folder goes back to it when it is open, and opens it on top when it is not")
    func revealingAFolder() async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let trips = screen(TestPath.docsTrips, TestFolder.trips)
        let store = makeStore(origin: .favorites, screens: [docs, trips], forward: [docs])

        await store.send(.folderRevealed(path: TestFolder.docs, title: TestFolder.docs, itemID: TestPath.docsAText)) {
            $0.forwardStack = []
            $0.path.pop(from: 1)
            $0.path[id: 0]?.reveal = .select(TestPath.docsAText)
        }
    }

    @Test("Revealing a folder that is not open pushes it, and the root clears the stack")
    func revealingANewFolderAndTheRoot() async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let store = makeStore(origin: .favorites, screens: [docs])

        await store.send(.folderRevealed(
            path: TestPath.docsTrips,
            title: TestFolder.trips,
            itemID: TestPath.docsAText
        )) {
            var opened = screen(TestPath.docsTrips, TestFolder.trips)
            opened.reveal = .select(TestPath.docsAText)
            $0.path[id: 1] = opened
        }
        await store.send(.folderRevealed(path: "", title: "", itemID: TestPath.docsAText)) {
            $0.path.removeAll()
        }
    }

    @Test("Jumping from Favorites keeps what was left for Forward, and an open folder is popped to")
    func jumpingInFavorites() async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let trips = screen(TestPath.docsTrips, TestFolder.trips)
        let store = makeStore(origin: .favorites, screens: [docs, trips])

        await store.send(.folderJumped(path: TestFolder.docs, title: TestFolder.docs)) {
            $0.forwardStack = [trips]
            $0.path.pop(from: 1)
        }
        await store.send(.folderJumped(path: TestFolder.music, title: TestFolder.music)) {
            $0.forwardStack = []
            $0.path.removeAll()
            $0.path[id: 2] = screen(TestFolder.music, TestFolder.music)
        }
    }

    @Test("Jumping from Offline opens an offline screen in place of the open ones")
    func jumpingInOffline() async {
        let store = makeStore(
            origin: .offline,
            screens: [screen(TestFolder.docs, TestFolder.docs)],
            forward: [screen("Left", "Left")]
        )

        await store.send(.folderJumped(path: TestPath.docsTrips, title: TestFolder.trips)) {
            $0.forwardStack = []
            $0.path.removeAll()
            $0.path[id: 1] = screen(TestPath.docsTrips, TestFolder.trips, keptOffline: true)
        }
    }

    @Test("Back keeps the left folder for Forward, and Forward reopens it")
    func backAndForward() async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let store = makeStore(origin: .offline, screens: [docs])

        await store.send(.goBack) {
            $0.path.removeAll()
            $0.forwardStack = [docs]
        }
        await store.send(.goForward) {
            $0.forwardStack = []
            $0.path[id: 1] = docs
        }
    }

    @Test("Enclosing Folder from a favorite's own folder goes back, and Forward reopens it")
    func enclosingFolderFromAFavoritesFolder() async {
        let trips = screen(TestPath.docsTrips, TestFolder.trips)
        let store = makeStore(origin: .favorites, screens: [trips])

        await store.send(.goToEnclosingFolder) {
            $0.path.removeAll()
            $0.forwardStack = [trips]
        }
    }

    private let listed = FileItem(
        name: TestFile.capitalNewText,
        path: "",
        dateModified: MockDate.date,
        size: 0,
        kind: TestKind.text
    )

    private func listingStore() -> TestStoreOf<BrowseStackFeature> {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])
        store.dependencies.filesClient.browse = { _, path in
            BrowseResult(items: [listed], access: BrowseFixtures.writableAccess, path: path)
        }
        store.dependencies.filesClient.favorites = { _ in throw FilesClientError.offline }
        return store
    }

    private func receiveRefreshOfTheOnlyScreen(_ store: TestStoreOf<BrowseStackFeature>) async {
        await store.receive(\.path[id: 0].refreshButtonTapped) {
            $0.path[id: 0]?.phase = .loading
        }
        await store.receive(\.path[id: 0].itemsResponse.success) {
            $0.path[id: 0]?.phase = .loaded
            $0.path[id: 0]?.items = [listed]
            $0.path[id: 0]?.access = BrowseFixtures.writableAccess
        }
        await store.receive(\.path[id: 0].offline.availabilityRequested)
        await store.receive(.path(.element(id: 0, action: .delegate(.listingAnswered(.ok)))))
        await store.receive(\.path[id: 0].offline.offlineAvailabilityComputed)
    }

    @Test("Refreshing everything asks every screen on the stack to refresh")
    func refreshingEverything() async {
        let store = listingStore()

        await store.send(.refreshAllRequested)
        await receiveRefreshOfTheOnlyScreen(store)
    }

    @Test("Refreshing one folder asks the screens showing it")
    func refreshingTheScreensShowingAFolder() async {
        let store = listingStore()

        await store.send(.refreshRequested(path: TestFolder.docs))
        await receiveRefreshOfTheOnlyScreen(store)
    }

    @Test("Refreshing nothing asks nothing", arguments: [
        BrowseStackFeature.Action.refreshAllRequested,
        .refreshRequested(path: TestFolder.docs),
        .offlineAvailabilityRequested,
    ])
    func refreshingAnEmptyStack(action: BrowseStackFeature.Action) async {
        let store = makeStore(origin: .favorites)

        await store.send(action)
    }

    @Test("Refreshing one folder leaves the others alone")
    func refreshingOneFolderLeavesTheOthersAlone() async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.refreshRequested(path: "Elsewhere"))
    }

    @Test("A change in what is kept offline reaches every screen")
    func offlineAvailabilityReachesEveryScreen() async {
        let store = makeStore(origin: .offline, screens: [
            screen(TestFolder.docs, TestFolder.docs),
            screen(TestPath.docsTrips, TestFolder.trips),
        ])

        await store.send(.offlineAvailabilityRequested)
        await store.receive(\.path[id: 0].offlineAvailabilityRequested)
        await store.receive(\.path[id: 1].offlineAvailabilityRequested)
        await store.receive(\.path[id: 0].offline.availabilityRequested)
        await store.receive(\.path[id: 1].offline.availabilityRequested)
    }

    @Test("Leaving with the toolbar's Back keeps the levels for Forward in Favorites only", arguments: [
        BrowseStackFeature.Origin.favorites,
        .offline,
    ])
    func poppingFromTheToolbar(origin: BrowseStackFeature.Origin) async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let trips = screen(TestPath.docsTrips, TestFolder.trips)
        let store = makeStore(origin: origin, screens: [docs, trips])

        await store.send(.path(.popFrom(id: 1))) {
            $0.path.pop(from: 1)
            if origin == .favorites {
                $0.forwardStack = [trips]
            }
        }
    }

    @Test("A change to what a folder holds refreshes every screen")
    func changedContentsRefreshEveryScreen() async {
        let store = listingStore()

        await store.send(.path(.element(id: 0, action: .delegate(.directoryContentsChanged))))
        await store.receive(\.refreshAllRequested)
        await receiveRefreshOfTheOnlyScreen(store)
    }

    @Test("A popped folder's last view action reaches no screen")
    func lateActionAfterPop() async {
        let docs = screen("Documents", "Documents")
        let store = makeStore(origin: .offline, screens: [docs])
        let id = store.state.path.ids[0]
        await store.send(.goBack) {
            $0.path.removeAll()
            $0.forwardStack = [docs]
        }

        await store.send(.path(.element(id: id, action: .search(.searchOnDeviceInputsChanged))))
    }
}
