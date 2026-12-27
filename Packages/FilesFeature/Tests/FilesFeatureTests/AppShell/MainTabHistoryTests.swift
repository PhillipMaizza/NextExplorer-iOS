import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesShared
import FilesSupportTestSupport
import FilesTrash
import Testing
import TestUtils

@MainActor
@Suite(.isolatedDependencies)
struct MainTabHistoryTests {
    private func folder(_ path: String) -> BrowseFeature.State {
        BrowseFeature.State(serverURL: TestHost.serverURL, directoryPath: path, title: path)
    }

    @Test
    func backAndForwardFollowTheVisibleTab() {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        #expect(!state.canGoBack)
        #expect(!state.canGoForward)

        state.browse.path.append(folder(TestPath.docsLowercase))
        #expect(state.canGoBack)

        state.browse.goBack()
        #expect(!state.canGoBack)
        #expect(state.canGoForward)

        state.selectedTab = .shared
        #expect(!state.canGoBack)
        #expect(!state.canGoForward)
    }

    @Test
    func backAndForwardLeaveAndReopenAFolderOpenedFromOffline() async {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .downloads
        #expect(!state.canGoBack)

        let docs = folder(TestPath.docsLowercase)
        state.downloads.stack.forwardStack = [docs]
        let store = TestStore(initialState: state) { MainTabFeature() }

        await store.send(.forwardRequested)
        await store.receive(\.downloads.stack.goForward) {
            $0.downloads.stack.forwardStack = []
            $0.downloads.stack.path[id: 0] = docs
        }
        #expect(store.state.canGoBack)
        #expect(store.state.canGoUp)

        await store.send(.backRequested)
        await store.receive(\.downloads.stack.goBack) {
            $0.downloads.stack.path.removeAll()
            $0.downloads.stack.forwardStack = [docs]
        }
        #expect(!store.state.canGoBack)
    }

    @Test("The inspector state follows the tab on screen, and closing it reaches that tab")
    func inspectorFollowsTheVisibleTab() async {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .favorites
        state.favorites.inspector.infoItem = BrowseFixtures.file(
            SampleName.notesText,
            in: TestPath.docsLowercase,
            size: 1
        )
        state.favorites.inspector.infoPhase = .loaded
        #expect(state.isInspectorOpen)

        state.selectedTab = .browse
        #expect(!state.isInspectorOpen)

        state.selectedTab = .favorites
        let store = TestStore(initialState: state) { MainTabFeature() }
        await store.send(.closeInspectorRequested)
        await store.receive(\.favorites.closeInspectorRequested)
        await store.receive(\.favorites.inspector.infoDismissed) {
            $0.favorites.inspector.infoItem = nil
            $0.favorites.inspector.infoPhase = .idle
        }
        #expect(!store.state.isInspectorOpen)
    }

    @Test("A folder pushed in Favorites owns the inspector over the list under it")
    func inspectorOfAFolderPushedInFavorites() async {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .favorites
        var pushed = folder(TestPath.docsLowercase)
        pushed.inspector.infoItem = BrowseFixtures.file(SampleName.notesText, in: TestPath.docsLowercase, size: 1)
        pushed.inspector.infoPhase = .loaded
        state.favorites.stack.path.append(pushed)
        #expect(state.isInspectorOpen)

        let store = TestStore(initialState: state) { MainTabFeature() }
        await store.send(.closeInspectorRequested)
        await store.receive(\.favorites.closeInspectorRequested)
        await store.receive(\.favorites.stack.path[id: 0].inspector.infoDismissed) {
            $0.favorites.stack.path[id: 0]?.inspector.infoItem = nil
            $0.favorites.stack.path[id: 0]?.inspector.infoPhase = .idle
        }
        #expect(!store.state.isInspectorOpen)
    }

    @Test("Closing the inspector from the shell clears the Offline table selection")
    func inspectorOfTheOfflineTab() async {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .downloads
        state.downloads.serverURL = TestHost.serverURL
        state.downloads.tableSelection = [SampleName.notesText]
        #expect(state.isInspectorOpen)

        let store = TestStore(initialState: state) { MainTabFeature() }
        await store.send(.closeInspectorRequested)
        await store.receive(\.downloads.closeInspectorRequested) { $0.downloads.tableSelection = [] }
        #expect(!store.state.isInspectorOpen)
    }

    @Test("Closing the inspector from the shell closes the inspected shared item")
    func inspectorOfTheSharedTab() async throws {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .shared
        #expect(!state.isInspectorOpen)
        state.shared.byMe = [
            Share(
                id: "1",
                shareToken: "tok1",
                ownerId: "me",
                sourcePath: TestPath.docsLowercase,
                isDirectory: true,
                accessMode: .readonly,
                sharingType: .anyone,
                hasPassword: false,
                createdAt: MockDate.date,
                updatedAt: MockDate.date
            ),
        ]
        let id = try #require(state.shared.items(for: .byMe).first?.id)
        state.shared.detail = SharedFeature.Detail(segment: .byMe, id: id)
        #expect(state.isInspectorOpen)

        let store = TestStore(initialState: state) { MainTabFeature() }
        await store.send(.closeInspectorRequested)
        await store.receive(\.shared.detailDismissed) { $0.shared.detail = nil }
        #expect(!store.state.isInspectorOpen)
    }

    @Test
    func backInTrashClimbsThenClosesTheDeletedFolder() async {
        var state = MainTabFeature.State(serverURL: TestHost.serverURL, user: User.preview)
        state.selectedTab = .trash
        #expect(!state.canGoBack)

        let deleted = TrashItem(id: "t2", name: SampleName.photos, isDirectory: true)
        state.trash.folder = TrashFolderFeature.State(serverURL: TestHost.serverURL, item: deleted)
        #expect(state.canGoBack)
        #expect(state.canGoUp)

        let store = TestStore(initialState: state) { MainTabFeature() }
        await store.send(.backRequested)
        await store.receive(\.trash.folderUpRequested)
        await store.receive(\.trash.folder.dismiss) {
            $0.trash.folder = nil
        }
        #expect(!store.state.canGoBack)
        #expect(!store.state.canGoUp)
    }

    @Test
    func backClosesTheTrashBeforeLeavingAFolder() async {
        var state = BrowseTabFeature.State(serverURL: TestHost.serverURL)
        state.path.append(folder(TestPath.docsLowercase))
        state.trash = TrashFeature.State(serverURL: TestHost.serverURL)
        #expect(state.canGoBackFromScreen)

        let store = TestStore(initialState: state) { BrowseTabFeature() }
        await store.send(.goBack) {
            $0.trash = nil
        }
    }
}
