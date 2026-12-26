import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
@testable import FilesShared
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct OfflineEnclosingFolderTests: MainTabTestSupport {
    @Test("A kept item's menu hands its path up to be shown in its folder", arguments: [
        OfflinePinnedRoot(path: TestPath.docsAText, isDirectory: false),
        OfflinePinnedRoot(path: TestPath.mediaPhotos, isDirectory: true),
    ])
    func menuHandsThePathUp(_ root: OfflinePinnedRoot) async {
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: serverURL)) {
            OfflineTabFeature()
        }

        await store.send(.enclosingFolderButtonTapped(root))
        await store.receive(.delegate(.showInEnclosingFolder(path: root.path)))
    }

    @Test("A kept item inside a folder is selected there in Browse, not opened")
    func nestedItemIsSelectedInBrowse() async {
        let store = makeStore(makeState { $0.selectedTab = .downloads })

        await store.send(.downloads(.delegate(.showInEnclosingFolder(path: TestPath.docsAText)))) {
            $0.selectedTab = .browse
        }
        await store.receive(\.browse.itemRevealRequested) {
            $0.browse.path[id: 0] = folder(TestFolder.docs, revealing: TestPath.docsAText)
            $0.recentFolders = [TestFolder.docs]
        }
    }

    @Test("A kept item at the top level is selected in the root of Browse")
    func topLevelItemIsSelectedInTheRoot() async {
        let store = makeStore(makeState {
            $0.selectedTab = .downloads
            $0.browse.path.append(folder(TestFolder.inbox))
        })

        await store.send(.downloads(.delegate(.showInEnclosingFolder(path: TestFolder.docs)))) {
            $0.selectedTab = .browse
        }
        await store.receive(\.browse.itemRevealRequested) {
            $0.browse.path.removeAll()
            $0.browse.root.reveal = .select(TestFolder.docs)
        }
    }

    @Test("A kept item inside a received share is selected there in the Shared tab")
    func itemInAReceivedShareOpensShared() async {
        let path = TestPath.receivedShare + "/" + TestFolder.docs
        let store = makeStore(makeState { $0.selectedTab = .downloads })

        await store.send(.downloads(.delegate(.showInEnclosingFolder(path: path)))) {
            $0.selectedTab = .shared
        }
        await store.receive(\.sharedBrowse.itemRevealRequested) {
            $0.sharedBrowse.path[id: 0] = folder(
                TestPath.receivedShare,
                title: L10n.Shared.sharedWithMe,
                revealing: path
            )
        }
    }

    @Test("A kept received share opens the Shared with me list, as no folder holds it")
    func receivedShareOpensSharedWithMe() async {
        let store = makeStore(makeState { $0.selectedTab = .downloads }) {
            $0.filesClient.sharedWithMeLinks = { _ in [] }
        }

        await store.send(.downloads(.delegate(.showInEnclosingFolder(path: TestPath.receivedShare))))
        await store.receive(\.sharedWithMeRequested) { $0.selectedTab = .shared }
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

    private func folder(
        _ path: String,
        title: String? = nil,
        revealing itemID: FileItem.ID? = nil
    ) -> BrowseFeature.State {
        var folder = BrowseFeature.State(serverURL: serverURL, directoryPath: path, title: title ?? path)
        folder.reveal = itemID.map(BrowseReveal.select)
        return folder
    }
}
