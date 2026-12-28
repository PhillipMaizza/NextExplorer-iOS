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
}
