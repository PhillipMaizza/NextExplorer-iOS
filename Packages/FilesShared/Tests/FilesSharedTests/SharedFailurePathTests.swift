import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedFailurePathTests {
    private let error = FilesClientError.server(statusCode: 500)

    private func share() -> Share {
        Share(
            id: "s1", shareToken: "tok", ownerId: "me", sourcePath: TestPath.docsLowercase, isDirectory: true,
            accessMode: .readonly, sharingType: .anyone, hasPassword: false, createdAt: MockDate.date,
            updatedAt: MockDate.date
        )
    }

    @Test("A failed load of an empty list shows the failure page for that list only")
    func aFailedFirstLoadShowsTheFailure() async {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.phases[.byMe] = .loading
        let store = TestStore(initialState: state) { SharedFeature() }

        await store.send(.sharesResponse(.byMe, .failure(error))) { $0.phases[.byMe] = .failure(error) }
    }

    @Test("A failed refresh keeps the links on screen and reports the error as a message")
    func aFailedRefreshKeepsTheLinks() async {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.byMe = [share()]
        state.phases[.byMe] = .loading
        let store = TestStore(initialState: state) { SharedFeature() }

        await store.send(.sharesResponse(.byMe, .failure(error))) {
            $0.phases[.byMe] = .loaded
            $0.actionErrorMessage = error.message(titled: L10n.Error.refreshFailed)
        }
        #expect(store.state.byMe.count == 1)
    }
}
