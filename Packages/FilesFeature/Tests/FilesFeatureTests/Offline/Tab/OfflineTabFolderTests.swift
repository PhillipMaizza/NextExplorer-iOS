import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

/// Opening a pinned folder from the Offline tab, and what the tab forwards from the screens it pushes.
@Suite(.isolatedDependencies)
@MainActor
struct OfflineTabFolderTests {
    private enum Constants {
        static let childPath = "Docs/Trips/Nested"
        static let childName = "Nested"
    }

    private func makeStore(serverURL: URL? = BrowseTestSupport.serverURL) -> TestStoreOf<OfflineTabFeature> {
        TestStore(initialState: OfflineTabFeature.State(serverURL: serverURL)) {
            OfflineTabFeature()
        }
    }

    /// Every screen the Offline tab pushes is an offline screen.
    private func browseScreen(_ path: String, _ title: String) -> BrowseFeature.State {
        var screen = BrowseFeature.State(serverURL: BrowseTestSupport.serverURL, directoryPath: path, title: title)
        screen.isKeptOffline = true
        return screen
    }

    @Test
    func tappingAPinnedFolderOpensItAsABrowseScreen() async {
        let store = makeStore()

        await store.send(.openFolderButtonTapped(path: TestPath.docsTrips))
        await store.receive(\.stack.folderJumped) {
            $0.stack.path[id: 0] = browseScreen(TestPath.docsTrips, TestFolder.trips)
        }
    }

    @Test
    func pinRequestsFromAPushedScreenGoUpToTheShell() async {
        var state = OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.stack.path.append(browseScreen(TestPath.docsTrips, TestFolder.trips))
        let store = TestStore(initialState: state) { OfflineTabFeature() }
        let child = BrowseFixtures.folder(Constants.childName, in: TestPath.docsTrips)

        await store.send(.stack(.path(.element(id: 0, action: .delegate(.tab(.offlinePinRequested([child])))))))
        await store.receive(.stack(.delegate(.browse(.tab(.offlinePinRequested([child]))))))
        await store.receive(.delegate(.tab(.offlinePinRequested([child]))))
        await store.send(.stack(.path(.element(
            id: 0,
            action: .delegate(.tab(.offlineUnpinRequested(path: Constants.childPath)))
        ))))
        await store.receive(.stack(.delegate(.browse(.tab(.offlineUnpinRequested(path: Constants.childPath))))))
        await store.receive(.delegate(.tab(.offlineUnpinRequested(path: Constants.childPath))))
    }

    struct Request: Sendable, CustomTestStringConvertible {
        let fromScreen: BrowseFeature.Action.Delegate
        let upward: OfflineTabFeature.Action.Delegate

        var testDescription: String {
            "\(upward)"
        }
    }

    @Test(
        "A folder opened from the Offline tab can upload, download, save, star and share like one in Browse",
        arguments: [
            Request(
                fromScreen: .tab(.uploadRequested([BrowseFixtures.upload])),
                upward: .tab(.uploadRequested([BrowseFixtures.upload]))
            ),
            Request(
                fromScreen: .tab(.downloadRequested([BrowseFixtures.textFile])),
                upward: .tab(.downloadRequested([BrowseFixtures.textFile]))
            ),
            Request(
                fromScreen: .tab(.saveRequested([BrowseFixtures.saveRequest])),
                upward: .tab(.saveRequested([BrowseFixtures.saveRequest]))
            ),
            Request(fromScreen: .tab(.favoritesChanged), upward: .tab(.favoritesChanged)),
            Request(fromScreen: .tab(.goToSharedTab), upward: .tab(.goToSharedTab)),
        ]
    )
    func requestsFromAPushedFolderGoUpToTheShell(_ request: Request) async {
        var state = OfflineTabFeature.State(serverURL: BrowseTestSupport.serverURL)
        state.stack.path.append(browseScreen(TestPath.docsTrips, TestFolder.trips))
        let store = TestStore(initialState: state) { OfflineTabFeature() }

        await store.send(.stack(.path(.element(id: 0, action: .delegate(request.fromScreen)))))
        await store.receive(.stack(.delegate(.browse(request.fromScreen))))
        await store.receive(.delegate(request.upward))
    }
}
