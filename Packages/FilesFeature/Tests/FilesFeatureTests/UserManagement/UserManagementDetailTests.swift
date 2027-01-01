import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesFeature
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementDetailTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test
    func tappingAUserOpensDetailAndSeedsTheProfileForm() async {
        var state = loadedState([makeUser(id: "2")])
        state.detailTab = .security
        state.detailErrorMessage = TestValue.outdated
        let store = makeStore(state)

        await store.send(.userTapped("2")) {
            $0.detailUserID = "2"
            $0.detailTab = .profile
            $0.detailErrorMessage = nil
            $0.editDisplayName = TestUser.user2Name
            $0.editUsername = TestUser.user2
            $0.editEmail = TestUser.user2Email
        }
        #expect(volumeLoads.value.isEmpty)
        #expect(featureCalls.value == 0)
    }

    @Test
    func tappingAnUnknownUserDoesNothing() async {
        let store = makeStore(loadedState([makeUser(id: "2")]))

        await store.send(.userTapped("404"))
    }

    @Test
    func openingDetailRetriesAFailedFeatureFlagLoad() async {
        var state = loadedState([makeUser(id: "2")])
        state.isUserVolumesEnabled = nil
        let store = makeStore(state, features: { ServerFeatures(isUserVolumesEnabled: true) })

        await store.send(.userTapped("2")) {
            $0.detailUserID = "2"
            $0.editDisplayName = TestUser.user2Name
            $0.editUsername = TestUser.user2
            $0.editEmail = TestUser.user2Email
        }
        await store.receive(\.featuresResponse) {
            $0.isUserVolumesEnabled = true
        }
        #expect(featureCalls.value == 1)
    }

    @Test
    func openingDetailLoadsVolumesWhenTheFeatureIsOn() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], isVolumesEnabled: true),
            volumes: { [projects] _ in [projects] }
        )

        await store.send(.userTapped("2")) {
            $0.detailUserID = "2"
            $0.editDisplayName = TestUser.user2Name
            $0.editUsername = TestUser.user2
            $0.editEmail = TestUser.user2Email
            $0.volumesPhase = .loading
        }
        await store.receive(\.volumesResponse.success) {
            $0.volumesPhase = .loaded
            $0.volumes = [projects]
        }
        #expect(volumeLoads.value == ["2"])
    }

    @Test
    func aVolumesLoadFailureIsShownInTheDetailBanner() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true),
            volumes: { _ in throw FilesClientError.server(statusCode: 500) }
        )

        await store.send(.detailTabChanged(.volumes)) {
            $0.detailTab = .volumes
            $0.volumesPhase = .loading
        }
        await store.receive(\.volumesResponse.failure) {
            $0.volumesPhase = .failed(L10n.Error.server(500))
            $0.detailErrorMessage = L10n.Error.server(500)
        }
    }

    @Test
    func theVolumesTabLoadsLazilyOnlyWhenNothingIsLoaded() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true),
            volumes: { [projects] _ in [projects] }
        )

        await store.send(.detailTabChanged(.security)) { $0.detailTab = .security }
        #expect(volumeLoads.value.isEmpty)

        await store.send(.detailTabChanged(.volumes)) {
            $0.detailTab = .volumes
            $0.volumesPhase = .loading
        }
        await store.receive(\.volumesResponse.success) {
            $0.volumesPhase = .loaded
            $0.volumes = [projects]
        }

        await store.send(.detailTabChanged(.security)) { $0.detailTab = .security }
        await store.send(.detailTabChanged(.volumes)) { $0.detailTab = .volumes }
        #expect(volumeLoads.value == ["2"])
    }

    @Test
    func theVolumesTabNeverLoadsWhenTheFeatureIsOff() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"), volumes: { _ in [] })

        await store.send(.detailTabChanged(.volumes)) { $0.detailTab = .volumes }
        #expect(volumeLoads.value.isEmpty)
    }

    @Test
    func dismissingTheDetailDropsAVolumesLoadStillInFlight() async {
        let gate = AsyncGate()
        let store = makeStore(
            loadedState([makeUser(id: "2")], isVolumesEnabled: true),
            volumes: { [projects] _ in
                try await gate.wait()
                return [projects]
            }
        )

        await store.send(.userTapped("2")) {
            $0.detailUserID = "2"
            $0.editDisplayName = TestUser.user2Name
            $0.editUsername = TestUser.user2
            $0.editEmail = TestUser.user2Email
            $0.volumesPhase = .loading
        }
        await store.send(.detailDismissed) {
            $0.detailUserID = nil
            $0.volumesPhase = .idle
        }
        await store.finish()
        #expect(store.state.volumes.isEmpty)
    }

    @Test
    func dismissingTheDetailDropsAProfileSaveStillInFlight() async {
        let gate = AsyncGate()
        let unchanged = makeUser(id: "2")
        let store = makeStore(loadedState([unchanged], detail: "2"), updateUser: {
            try await gate.wait()
            return unchanged
        })

        await store
            .send(.binding(.set(\.editDisplayName, TestValue.renamed))) { $0.editDisplayName = TestValue.renamed }
        await store.send(.saveProfileTapped) { $0.running.insert(.savingProfile) }
        await store.send(.detailDismissed) {
            $0.detailUserID = nil
            $0.running.remove(.savingProfile)
        }
        await store.finish()
        #expect(store.state.toast == nil)
    }

    @Test
    func tappingAnotherUserDropsAProfileSaveStillInFlight() async {
        let gate = AsyncGate()
        let first = makeUser(id: "2")
        let second = makeUser(id: "3")
        let store = makeStore(loadedState([first, second], detail: "2"), updateUser: {
            try await gate.wait()
            return first
        })

        await store
            .send(.binding(.set(\.editDisplayName, TestValue.renamed))) { $0.editDisplayName = TestValue.renamed }
        await store.send(.saveProfileTapped) { $0.running.insert(.savingProfile) }
        await store.send(.userTapped("3")) {
            $0.detailUserID = "3"
            $0.running.remove(.savingProfile)
            $0.editDisplayName = second.displayName ?? ""
            $0.editUsername = second.username
            $0.editEmail = second.email ?? ""
        }
        await store.finish()
        #expect(store.state.toast == nil)
    }

    @Test
    func dismissingTheDetailDropsAPendingGrantAdminConfirmation() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([user], detail: "2"))

        await store.send(.grantAdminTapped) { $0.userToGrantAdmin = user }
        await store.send(.detailDismissed) {
            $0.detailUserID = nil
            $0.userToGrantAdmin = nil
        }
    }
}
