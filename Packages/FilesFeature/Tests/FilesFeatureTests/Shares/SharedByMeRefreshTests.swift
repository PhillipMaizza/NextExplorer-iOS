import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedByMeRefreshTests {
    @Test("A refresh asked for the links I made switches to them and reloads everything from scratch")
    func byMeRefreshSwitchesSegmentAndDropsEveryLoadedPhase() async {
        let share = Share(
            id: "1", shareToken: "tok1", ownerId: "me", sourcePath: "Documents/Report.pdf", sourceName: nil,
            isDirectory: false, accessMode: .readonly, sharingType: .anyone, hasPassword: false, expiresAt: nil,
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.segment = .withMe
        state.phases = [.withMe: .loaded, .byMe: .loaded]
        state.requestedShareFileIDs = ["stale"]
        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [share] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.byMeRefreshRequested) {
            $0.segment = .byMe
            $0.phases = [.byMe: .loading]
            $0.requestedShareFileIDs = []
        }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [share]
        }
        await store.receive(\.usersResponse)
    }
}
