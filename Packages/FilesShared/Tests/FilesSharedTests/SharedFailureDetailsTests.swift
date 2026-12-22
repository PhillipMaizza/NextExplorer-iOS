import ComposableArchitecture
@testable import FilesShared
import FilesSupport
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedFailureDetailsTests {
    @Test
    func detailsButtonShowsAndHidesTheFailureStatus() async {
        let store = TestStore(initialState: SharedFeature.State(serverURL: TestHost.serverURL)) {
            SharedFeature()
        }

        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .shown }
        await store.send(.failureDetailsButtonTapped) { $0.failureDetails = .hidden }
    }
}
