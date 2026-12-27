import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct LaunchFolderMenuRoutingTests: FavoritesTestSupport {
    @Test("A favorite's menu hands its folder up as the home folder request")
    func favoriteMenuRequestsTheFolder() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: serverURL)) {
            FavoritesFeature()
        }
        await store.send(.launchFolderToggleButtonTapped(path: TestPath.mediaPhotos))
        await store.receive(.delegate(.tab(.launchFolderToggleRequested(path: TestPath.mediaPhotos))))
    }

    @Test("A kept folder's menu hands its path up as the home folder request")
    func offlineMenuRequestsTheFolder() async {
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: TestHost.serverURL)) {
            OfflineTabFeature()
        }
        let root = OfflinePinnedRoot(path: TestPath.mediaPhotos, isDirectory: true)
        await store.send(.pinnedLaunchFolderToggleButtonTapped(root))
        await store.receive(.delegate(.tab(.launchFolderToggleRequested(path: TestPath.mediaPhotos))))
    }

    @Test("The Main tab turns a request from any tab into the one home folder question")
    func mainTabRoutesEveryRequest() async {
        let state = MainTabFeature.State(
            serverURL: TestHost.serverURL,
            user: User(id: "1", username: TestUser.jane, email: nil, roles: [])
        )
        let store = TestStore(initialState: state) {
            MainTabFeature()
        } withDependencies: {
            $0.launchFolders = .inMemory()
        }

        await store.send(.favorites(.delegate(.tab(.launchFolderToggleRequested(path: TestPath.mediaPhotos))))) {
            $0.$launchFolder.withLock { $0 = TestPath.mediaPhotos }
        }
        await store.receive(\.launchFolderChoice.toggleRequested) {
            $0.launchFolderChoice.notice = .set(TestPath.mediaPhotos)
        }
    }
}
