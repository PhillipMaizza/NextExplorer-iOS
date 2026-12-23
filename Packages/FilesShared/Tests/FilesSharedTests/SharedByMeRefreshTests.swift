import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesShared
import FilesSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SharedByMeRefreshTests {
    @Test("A refresh asked for the links I made switches to them and reloads everything from scratch")
    func byMeRefreshSwitchesSegmentAndDropsEveryLoadedPhase() async {
        let share = Share(
            id: "1", shareToken: "tok1", ownerId: "me", sourcePath: TestPath.documentsReportPDF, sourceName: nil,
            isDirectory: false, accessMode: .readonly, sharingType: .anyone, hasPassword: false, expiresAt: nil,
            createdAt: MockDate.date, updatedAt: MockDate.date
        )
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.segment = .withMe
        state.phases = [.withMe: .loaded, .byMe: .loaded]
        state.requestedShareFileIDs = [TestValue.stale]
        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [share] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.byMeRefreshRequested) {
            $0.segment = .byMe
            $0.phases = [.byMe: .loaded]
            $0.requestedShareFileIDs = []
        }
        await store.receive(\.sharesResponse) {
            $0.phases[.byMe] = .loaded
            $0.dataSources[.byMe] = .live
            $0.byMe = [share]
        }
        await store.receive(\.usersResponse)
    }

    @Test("A pull to refresh over a loaded, empty segment keeps its empty guide up instead of the skeleton")
    func refreshKeepsALoadedEmptySegmentLoaded() async {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.phases = [.byMe: .loaded, .withMe: .loaded]
        let store = TestStore(initialState: state) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.mySharedLinks = { _ in [] }
            $0.filesClient.shareableUsers = { _ in [] }
        }

        await store.send(.refreshRequested) {
            $0.phases = [.byMe: .loaded]
        }
        await store.receive(\.sharesResponse) {
            $0.dataSources[.byMe] = .live
        }
        await store.receive(\.usersResponse)
    }

    @Test("Showing the tab again re-reads the segment on screen once it has loaded, and not before")
    func reopenedRevalidatesOnlyALoadedSegment() async {
        var loaded = SharedFeature.State(serverURL: TestHost.serverURL)
        loaded.segment = .withMe
        loaded.phases = [.withMe: .loaded]
        let calls = LockIsolated(0)
        let store = TestStore(initialState: loaded) {
            SharedFeature()
        } withDependencies: {
            $0.filesClient.sharedWithMeLinks = { _ in
                calls.withValue { $0 += 1 }
                return []
            }
        }

        await store.send(.reopened)
        await store.receive(\.segmentChanged)
        await store.receive(\.sharesResponse) { $0.dataSources[.withMe] = .live }
        #expect(calls.value == 1)
    }

    @Test("Showing the tab before its first load finishes leaves the load alone", arguments: [DataPhase.idle, .loading])
    func reopenedWaitsForAFirstLoad(phase: DataPhase) async {
        var state = SharedFeature.State(serverURL: TestHost.serverURL)
        state.phases = [.byMe: phase]
        let store = TestStore(initialState: state) { SharedFeature() }

        await store.send(.reopened)
    }
}
