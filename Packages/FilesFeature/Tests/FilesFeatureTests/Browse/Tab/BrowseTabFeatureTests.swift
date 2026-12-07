import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct BrowseTabFeatureTests {
    let serverURL = BrowseTestSupport.serverURL
    let readOnlyAccess = BrowseTestSupport.readOnlyAccess

    func screen(_ path: String, title: String? = nil) -> BrowseFeature.State {
        BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: path,
            title: title ?? (path as NSString).lastPathComponent
        )
    }

    func makeState(pushing paths: [String] = []) -> BrowseTabFeature.State {
        var state = BrowseTabFeature.State(serverURL: serverURL)
        for path in paths {
            state.path.append(screen(path))
        }
        return state
    }

    func makeStore(
        _ state: BrowseTabFeature.State? = nil,
        configure: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<BrowseTabFeature> {
        TestStore(initialState: state ?? makeState()) {
            BrowseTabFeature()
        } withDependencies: {
            $0.date = .constant(MockDate.date)
            configure(&$0)
        }
    }

    /// The load of a screen that answers with an empty listing: it asks for the folder, then for favorites.
    func finishRootLoad(_ store: TestStoreOf<BrowseTabFeature>, listing: AsyncGate) async {
        listing.open()
        await store.receive(\.root.itemsResponse.success) {
            $0.root.phase = .loaded
            $0.root.access = readOnlyAccess
        }
        await store.receive(\.root.favoritesResponse) {
            $0.root.hasLoadedFavorites = true
        }
    }

    func finishPathLoad(_ store: TestStoreOf<BrowseTabFeature>, id: StackElementID, listing: AsyncGate) async {
        listing.open()
        await store.receive(\.path[id: id].itemsResponse.success) {
            $0.path[id: id]?.phase = .loaded
            $0.path[id: id]?.access = readOnlyAccess
        }
        await store.receive(\.path[id: id].favoritesResponse) {
            $0.path[id: id]?.hasLoadedFavorites = true
        }
    }

    // MARK: Navigation

    @Test("Opening a folder from the root pushes it onto the path stack")
    func openingAFolderFromTheRootPushesItOntoThePathStack() async {
        let item = FileItem(
            name: SampleName.photos,
            path: "",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let store = makeStore()

        await store.send(.root(.delegate(.openFolder(item)))) {
            $0.path.append(screen(SampleName.photos))
        }
    }

    @Test("Opening a folder from a pushed screen pushes another level")
    func openingAFolderFromAPushedScreenPushesAnotherLevel() async {
        let nested = FileItem(
            name: "Vacation",
            path: SampleName.photos,
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let state = makeState(pushing: [SampleName.photos])
        let store = makeStore(state)

        await store.send(.path(.element(id: state.path.ids[0], action: .delegate(.openFolder(nested))))) {
            $0.path.append(screen("Photos/Vacation"))
        }
    }

    @Test("Opening a folder drops what Forward would have reopened")
    func openingAFolderClearsTheForwardStack() async {
        var state = makeState()
        state.forwardStack = [screen("Old")]
        let item = FileItem(
            name: SampleName.photos,
            path: "",
            dateModified: MockDate.date,
            size: 0,
            kind: FileItem.directoryKind
        )
        let store = makeStore(state)

        await store.send(.root(.delegate(.openFolder(item)))) {
            $0.forwardStack = []
            $0.path.append(screen(SampleName.photos))
        }
    }

    @Test("Navigating to a path replaces the entire stack with that folder, and keeps it when already open")
    func navigatingToANonEmptyPathReplacesTheEntirePathStack() async {
        let store = makeStore(makeState(pushing: ["A", "A/B"]))

        await store.send(.navigateToDirectory(path: SampleName.photos, title: SampleName.photos)) {
            $0.path = StackState([screen(SampleName.photos)])
        }
        await store.send(.navigateToDirectory(path: SampleName.photos, title: SampleName.photos))
    }

    @Test("Navigating to a folder already open lower in the stack pops back to it, loaded as it was")
    func navigatingToAnOpenParentPopsToIt() async {
        var state = makeState(pushing: ["A", "A/B"])
        state.path[id: state.path.ids[0]]?.phase = .loaded
        let store = makeStore(state)

        await store.send(.navigateToDirectory(path: "A", title: "A")) {
            $0.forwardStack = [$0.path.removeLast()]
        }
    }

    @Test("A search hit opens on top of the open folders, so Back returns to the previous one")
    func searchHitPushesOntoTheStack() async {
        let store = makeStore(makeState(pushing: ["A"]))

        await store.send(.navigateToItem(folder: SampleName.photos, title: SampleName.photos, revealing: nil)) {
            $0.path.append(screen(SampleName.photos))
        }
        await store.send(.navigateToItem(folder: SampleName.photos, title: SampleName.photos, revealing: nil))
        await store.send(.navigateToItem(folder: "", title: "Home", revealing: nil)) {
            $0.path = StackState()
        }
    }

    @Test("Navigating to the empty path clears the stack, and Forward can reopen what it left")
    func navigatingToAnEmptyPathClearsTheStackAndStaysOnRoot() async {
        let store = makeStore(makeState(pushing: ["A"]))

        await store.send(.navigateToDirectory(path: "", title: "Home")) {
            $0.forwardStack = [$0.path.removeLast()]
        }
    }

    @Test("An open path request from the root is forwarded to navigateToDirectory")
    func openPathDelegateFromTheRootForwardsToNavigateToDirectory() async {
        let store = makeStore()

        await store.send(.root(.delegate(.openPath(path: SampleName.photos, title: SampleName.photos))))
        await store.receive(\.navigateToDirectory) {
            $0.path[id: 0] = screen(SampleName.photos)
        }
    }

    @Test("An open path request from a pushed screen is forwarded to navigateToDirectory")
    func openPathDelegateFromAPushedScreenForwardsToNavigateToDirectory() async {
        let state = makeState(pushing: ["A"])
        let store = makeStore(state)

        await store.send(.path(.element(id: state.path.ids[0], action: .delegate(.openPath(path: "", title: "Home")))))
        await store.receive(.navigateToDirectory(path: "", title: "Home")) {
            $0.forwardStack = [$0.path.removeLast()]
        }
    }

    // MARK: Delegates bubbling up

    struct Bubble: Sendable, CustomTestStringConvertible {
        let fromScreen: BrowseFeature.Action.Delegate
        let upward: BrowseTabFeature.Action.Delegate

        var testDescription: String {
            "\(upward)"
        }
    }

    @Test(
        "What a screen asks of the app shell bubbles up, from the root and from a pushed screen alike",
        arguments: [
            Bubble(fromScreen: .favoritesChanged, upward: .favoritesChanged),
            Bubble(fromScreen: .openDownloadsTapped, upward: .openDownloadsTapped),
            Bubble(fromScreen: .goToSharedTab, upward: .goToSharedTab),
            Bubble(
                fromScreen: .uploadRequested([BrowseFixtures.upload]),
                upward: .uploadRequested([BrowseFixtures.upload])
            ),
            Bubble(
                fromScreen: .downloadRequested([BrowseFixtures.textFile]),
                upward: .downloadRequested([BrowseFixtures.textFile])
            ),
            Bubble(
                fromScreen: .saveRequested([BrowseFixtures.saveRequest]),
                upward: .saveRequested([BrowseFixtures.saveRequest])
            ),
        ]
    )
    func delegatesBubbleUp(_ bubble: Bubble) async {
        let state = makeState(pushing: [SampleName.photos])
        let store = makeStore(state)

        await store.send(.root(.delegate(bubble.fromScreen)))
        await store.receive(.delegate(bubble.upward))
        await store.send(.path(.element(id: state.path.ids[0], action: .delegate(bubble.fromScreen))))
        await store.receive(.delegate(bubble.upward))
    }

    // MARK: Pasting

    // MARK: Sync on app open

    // MARK: Menu bar commands
}
