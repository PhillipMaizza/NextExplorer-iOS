import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedUsersRefreshTests {
    private let serverURL = TestHost.serverURL

    @Test
    func refreshSupersedesTheInFlightUsersFetch() async {
        let gate = AsyncGate()
        let calls = LockIsolated(0)
        let store = TestStore(initialState: SharedFeature.State(serverURL: serverURL)) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [] }
            $0.filesClient.shareableUsers = { _ in
                let call = calls.withValue { value -> Int in
                    value += 1
                    return value
                }
                if call == 1 {
                    try await gate.wait()
                }
                return []
            }
        }

        await store.send(.refreshRequested) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
        }
        await store.send(.refreshRequested) { $0.phases[.byMe] = .loading }
        await store.receive(\.sharesResponse) { $0.phases[.byMe] = .loaded }
        await store.receive(\.usersResponse)
        gate.open()
        await store.finish()
    }
}
