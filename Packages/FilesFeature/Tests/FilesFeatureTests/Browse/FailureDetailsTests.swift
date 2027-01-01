import ComposableArchitecture
@testable import FilesFeature
import FilesSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct FailureDetailsTests {
    @Test
    func browseDetailsButtonShowsAndHidesTheFailureStatus() async {
        let state = BrowseFeature.State(
            serverURL: TestHost.serverURL,
            directoryPath: TestPath.filesDocuments,
            title: TestPath.filesDocuments
        )
        let store = TestStore(initialState: state) {
            BrowseFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }

    @Test
    func favoritesDetailsButtonShowsAndHidesTheFailureStatus() async {
        let store = TestStore(initialState: FavoritesFeature.State(serverURL: TestHost.serverURL)) {
            FavoritesFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }

    @Test
    func offlineTabDetailsButtonShowsAndHidesTheFailureStatus() async {
        let store = TestStore(initialState: OfflineTabFeature.State(serverURL: TestHost.serverURL)) {
            OfflineTabFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }
}
