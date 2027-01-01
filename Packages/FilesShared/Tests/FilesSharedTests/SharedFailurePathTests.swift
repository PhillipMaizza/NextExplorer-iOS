import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import FilesSupport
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
            $0.refreshFailures[.byMe] = $0.refreshFailures[.byMe].next(error)
        }
        #expect(store.state.byMe.count == 1)
    }

    @Test("The other list has no failure, a second one counts as new and a refresh that works clears it")
    func theFailureBelongsToItsList() async {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.byMe = [share()]
        state.phases[.byMe] = .loaded
        let none: RefreshFailure? = nil
        let first: RefreshFailure? = none.next(error)
        state.refreshFailures[.byMe] = first
        let store = TestStore(initialState: state) { SharedFeature() }

        await store.send(.sharesResponse(.byMe, .failure(error))) { $0.refreshFailures[.byMe] = first.next(error) }
        #expect(store.state.refreshFailures[.byMe] != first)
        #expect(store.state.refreshFailures[.withMe] == nil)

        await store.send(.sharesResponse(.withMe, .success([]))) {
            $0.phases[.withMe] = .loaded
            $0.dataSources[.withMe] = .live
        }
        await store.send(.sharesResponse(.byMe, .success([share()]))) {
            $0.dataSources[.byMe] = .live
            $0.refreshFailures[.byMe] = nil
        }
    }
}
