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
struct BrowseStackElementDelegateTests {
    private let serverURL = BrowseTestSupport.serverURL
    private let child = BrowseFixtures.folder(TestFolder.trips, in: TestFolder.docs)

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

    @Test("A folder opened from a screen is a new screen on top and drops what Forward could reopen")
    func openingAFolderFromAScreenInFavorites() async {
        let docs = screen(TestFolder.docs, TestFolder.docs)
        let store = makeStore(origin: .favorites, screens: [docs], forward: [docs])

        await store.send(.path(.element(id: 0, action: .delegate(.openFolder(child))))) {
            $0.forwardStack = []
            $0.path[id: 1] = BrowseNavigation.screen(for: child, serverURL: serverURL)
        }
    }

    @Test("A folder opened from a screen of the Offline tab is an offline screen")
    func openingAFolderFromAScreenInOffline() async {
        let store = makeStore(origin: .offline, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.openFolder(child))))) {
            $0.path[id: 1] = BrowseNavigation.screen(for: child, serverURL: serverURL, isKeptOffline: true)
        }
    }

    @Test("Opening a folder with no server does nothing")
    func openingAFolderWithNoServer() async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)], serverURL: nil)

        await store.send(.path(.element(id: 0, action: .delegate(.openFolder(child)))))
    }

    @Test("A path opened from a screen is a jump")
    func openingAPathIsAJump() async {
        let store = makeStore(origin: .offline, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.openPath(path: "", title: "Home")))))
        await store.receive(\.folderJumped) {
            $0.path.removeAll()
        }
    }

    @Test("Show in Folder from a screen reveals the folder in Favorites")
    func revealingFromAScreenInFavorites() async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.revealInFolder(
            path: TestPath.docsTrips,
            title: TestFolder.trips,
            itemID: TestPath.docsAText
        )))))
        await store.receive(\.folderRevealed) {
            var opened = screen(TestPath.docsTrips, TestFolder.trips)
            opened.reveal = .select(TestPath.docsAText)
            $0.path[id: 1] = opened
        }
    }

    @Test("Show in Folder from a screen of the Offline tab is ignored")
    func revealingFromAScreenInOffline() async {
        let store = makeStore(origin: .offline, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.revealInFolder(
            path: TestPath.docsTrips,
            title: TestFolder.trips,
            itemID: TestPath.docsAText
        )))))
    }

    private func keptScreens() -> [BrowseFeature.State] {
        var parent = BrowseFixtures.loadedState("", items: [])
        parent.isKeptOffline = true
        return [parent, screen(TestFolder.docs, TestFolder.docs, keptOffline: true)]
    }

    @Test("An emptied kept folder closes in Offline and tells the screens below")
    func anEmptiedKeptFolderInOffline() async {
        let store = makeStore(origin: .offline, screens: keptScreens())

        await store.send(.path(.element(id: 1, action: .delegate(.keptFolderEmptied(
            removedPaths: [TestPath.docsLowercase]
        ))))) {
            $0.path.pop(from: 1)
        }
        await store.receive(\.path[id: 0].keptItemsRemoved)
        await store.receive(\.path[id: 0].offline.keptItemsRemoved)
    }

    @Test("An emptied kept folder means nothing in Favorites")
    func anEmptiedKeptFolderInFavorites() async {
        let store = makeStore(origin: .favorites, screens: keptScreens())

        await store.send(.path(.element(id: 1, action: .delegate(.keptFolderEmptied(
            removedPaths: [TestPath.docsLowercase]
        )))))
    }

    @Test("The Downloads shortcut goes up from Favorites")
    func theDownloadsShortcutInFavorites() async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.openDownloadsButtonTapped))))
        await store.receive(.delegate(.browse(.openDownloadsButtonTapped)))
    }

    @Test("The Downloads shortcut stops at the Offline tab")
    func theDownloadsShortcutInOffline() async {
        let store = makeStore(origin: .offline, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(.openDownloadsButtonTapped))))
    }

    @Test("What a screen asks of the app goes up unchanged", arguments: [
        BrowseFeature.Action.Delegate.tab(.favoritesChanged),
        .tab(.uploadRequested([BrowseFixtures.upload])),
        .tab(.downloadRequested([BrowseFixtures.textFile])),
        .tab(.offlinePinRequested([BrowseFixtures.textFile])),
        .tab(.offlineUnpinRequested(path: TestPath.docsAText)),
        .tab(.saveRequested([BrowseFixtures.saveRequest])),
        .openTrashButtonTapped,
        .tab(.goToSharedTab),
    ])
    func requestsGoUp(delegate: BrowseFeature.Action.Delegate) async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(delegate))))
        await store.receive(.delegate(.browse(delegate)))
    }

    @Test("What a screen says about itself is left to the screen", arguments: [
        BrowseFeature.Action.Delegate.previewClosed,
        .renamed,
        .removed,
        .contentsChanged(.everything),
        .listingAnswered(.ok),
    ])
    func screenNewsStaysOnTheScreen(delegate: BrowseFeature.Action.Delegate) async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .delegate(delegate))))
    }

    @Test("Other actions of a screen and the stack's own delegate change nothing")
    func otherActionsChangeNothing() async {
        let store = makeStore(origin: .favorites, screens: [screen(TestFolder.docs, TestFolder.docs)])

        await store.send(.path(.element(id: 0, action: .padToastDismissed)))
        await store.send(.delegate(.browse(.tab(.favoritesChanged))))
    }
}
