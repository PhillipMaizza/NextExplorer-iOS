import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesShared
import FilesShareLinks
import FilesSupport
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ReceivedShareBrowseTests: MainTabTestSupport {
    private var screen: BrowseFeature.State {
        BrowseFeature.State(
            serverURL: serverURL,
            directoryPath: ReceivedShareFixtures.shareRoot,
            title: ReceivedShareFixtures.folderName
        )
    }

    private func openShare(_ store: TestStoreOf<MainTabFeature>) async {
        await store.send(.shared(.delegate(.openFolder(
            path: ReceivedShareFixtures.shareRoot,
            title: ReceivedShareFixtures.folderName
        ))))
        await store.receive(\.sharedBrowse.directoryOpenRequested) {
            $0.sharedBrowse.path[id: 0] = screen
        }
    }

    @Test("A received folder opens inside Shared, leaves Browse alone and stays out of Recent Folders")
    func receivedFolderOpensInsideShared() async {
        let store = makeStore(makeState { $0.selectedTab = .shared })
        await openShare(store)
        #expect(store.state.browse.path.isEmpty)
        #expect(store.state.selectedTab == .shared)
    }

    @Test("Back at the share root returns to the With me list, and Forward reopens the share")
    func backAtTheShareRootReturnsToWithMe() async {
        let store = makeStore(makeState { $0.selectedTab = .shared }) {
            $0.filesClient.sharedWithMeLinks = { _ in [] }
        }
        await openShare(store)

        await store.send(.backRequested)
        await store.receive(\.sharedBrowse.goBack) {
            $0.sharedBrowse.forwardStack = [screen]
            $0.sharedBrowse.path.removeAll()
        }
        await receiveWithMeList(store)

        await store.send(.forwardRequested)
        await store.receive(\.sharedBrowse.goForward) {
            $0.sharedBrowse.forwardStack = []
            $0.sharedBrowse.path[id: 1] = screen
        }
    }

    private func receiveWithMeList(_ store: TestStoreOf<MainTabFeature>) async {
        await store.receive(\.sharedBrowse.delegate, .openSharedWithMe)
        await store.receive(\.sharedWithMeRequested)
        await store.receive(\.sharedBrowse.pathCleared)
        await store.receive(\.shared.segmentChanged) {
            $0.shared.segment = .withMe
            $0.shared.phases[.withMe] = .loading
        }
        await store.receive(\.shared.sharesResponse) {
            $0.shared.phases[.withMe] = .loaded
            $0.shared.dataSources[.withMe] = .live
        }
    }

    @Test("Up at the share root also returns to the With me list")
    func upAtTheShareRootReturnsToWithMe() async {
        let store = makeStore(makeState { $0.selectedTab = .shared }) {
            $0.filesClient.sharedWithMeLinks = { _ in [] }
        }
        await openShare(store)

        await store.send(.enclosingFolderRequested)
        await store.receive(\.sharedBrowse.goToEnclosingFolder) {
            $0.sharedBrowse.forwardStack = [screen]
            $0.sharedBrowse.path.removeAll()
        }
        await receiveWithMeList(store)
    }

    @Test("Go to Folder with a share path opens it under Shared")
    func goToFolderWithASharePathOpensUnderShared() async {
        let store = makeStore(makeState { $0.macPrompt = .goToFolder(GoToFolderFeature.State()) })

        await store.send(.goToFolderRequested(ReceivedShareFixtures.shareRoot)) {
            $0.selectedTab = .shared
            $0.macPrompt = nil
        }
        await store.receive(\.sharedBrowse.directoryOpenRequested) {
            $0.sharedBrowse.path[id: 0] = BrowseFeature.State(
                serverURL: serverURL, directoryPath: ReceivedShareFixtures.shareRoot, title: ReceivedShareFixtures.token
            )
        }
    }

    @Test("Leaving a share for a folder outside it, as a search result does, opens it in Browse")
    func aPathOutsideTheShareOpensInBrowse() async {
        let store = makeStore(makeState { $0.selectedTab = .shared })
        await openShare(store)

        await store.send(.sharedBrowse(.directoryOpenRequested(path: TestPath.personalDocs, title: TestFolder.docs)))
        await store.receive(\.sharedBrowse.delegate) {
            $0.selectedTab = .browse
        }
        await store.receive(\.browse.directoryOpenRequested) {
            $0.recentFolders = [TestPath.personalDocs]
            $0.browse.path[id: 1] = BrowseFeature.State(
                serverURL: serverURL, directoryPath: TestPath.personalDocs, title: TestFolder.docs
            )
        }
    }
}

struct ReceivedSharePathTests {
    @Test("A received file is the one item inside its share, named and typed by the file")
    func receivedFileItem() throws {
        let item = try #require(ReceivedShareFixtures.received(isDirectory: false).receivedFileItem)
        #expect(item.id == "\(ReceivedShareFixtures.shareRoot)/\(ReceivedShareFixtures.fileName)")
        #expect(item.kind == "txt")
        #expect(ReceivedShareFixtures.received().receivedFileItem == nil)
    }

    @Test(
        "Only paths inside share/<token> belong to a received share",
        arguments: [
            ("share/abc", "share/abc"),
            ("share/abc/Photos/2024", "share/abc"),
            ("share", nil),
            ("personal/share/abc", nil),
            ("", nil),
        ] as [(String, String?)]
    )
    func shareRoot(path: String, expected: String?) {
        #expect(PersonalSpace.receivedShareRoot(of: path) == expected)
    }
}

@Suite(.isolatedDependencies)
@MainActor
struct ReceivedShareInfoTests {
    @Test("Get Info on a folder inside a received share loads its details but never the owner's disk")
    func infoInsideAShareSkipsTheOwnersDisk() async {
        let folder = BrowseFixtures.folder("Sub", in: ReceivedShareFixtures.shareRoot)
        let metadata = FileMetadata(
            path: folder.id,
            name: folder.name,
            kind: FileItem.directoryKind,
            size: 0,
            dateModified: MockDate.date,
            dateCreated: MockDate.date
        )
        let store = BrowseFixtures.store(BrowseFixtures.state(ReceivedShareFixtures.shareRoot, items: [folder])) {
            $0.filesClient.fetchMetadata = { _, _ in metadata }
        }

        await store.send(.inspector(.infoButtonTapped(folder))) {
            $0.inspector.infoItem = folder
            $0.inspector.infoPhase = .loading
        }
        await store.receive(\.inspector.delegate.tapped)
        await store.receive(\.inspector.infoMetadataResponse) {
            $0.inspector.infoPhase = .loaded
            $0.inspector.infoMetadata = metadata
        }
    }
}
