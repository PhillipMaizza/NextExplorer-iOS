import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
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
        let user = makeUser(id: "2")
        let state = loadedState([user])
        let store = makeStore(state)

        await store.send(.userButtonTapped("2")) {
            $0.detail = detailState(of: user, in: state)
        }
        #expect(volumeLoads.value.isEmpty)
        #expect(featureCalls.value == 0)
        #expect(store.state.detail?.editDisplayName == TestUser.user2Name)
        #expect(store.state.detail?.editUsername == TestUser.user2)
        #expect(store.state.detail?.editEmail == TestUser.user2Email)
    }

    @Test
    func tappingTheOpenUserAgainStartsItsScreenOver() async {
        let user = makeUser(id: "2")
        var state = loadedState([user], detail: "2")
        state.detail?.tab = .security
        state.detail?.failure = .init(operation: .savingProfile, message: TestValue.outdated)
        state.detail?.editDisplayName = TestValue.renamed
        let store = makeStore(state)

        await store.send(.userButtonTapped("2"))
        await store.receive(\.detail.presented.reopened) {
            $0.detail?.tab = .profile
            $0.detail?.failure = nil
            $0.detail?.editDisplayName = TestUser.user2Name
        }
    }

    @Test
    func tappingAnUnknownUserDoesNothing() async {
        let store = makeStore(loadedState([makeUser(id: "2")]))

        await store.send(.userButtonTapped("404"))
    }

    @Test
    func openingDetailRetriesAFailedFeatureFlagLoad() async {
        let user = makeUser(id: "2")
        var state = loadedState([user])
        state.isUserVolumesEnabled = nil
        let opened = state
        let store = makeStore(state, features: { ServerFeatures(isUserVolumesEnabled: true) })

        await store.send(.userButtonTapped("2")) {
            $0.detail = detailState(of: user, in: opened)
        }
        await store.receive(\.featuresResponse) {
            $0.isUserVolumesEnabled = true
        }
        #expect(featureCalls.value == 1)
    }

    @Test
    func openingDetailLoadsVolumesWhenTheFeatureIsOn() async {
        let user = makeUser(id: "2")
        let state = loadedState([user], isVolumesEnabled: true)
        let store = makeStore(state, volumes: { [projects] _ in [projects] })

        await store.send(.userButtonTapped("2")) {
            $0.detail = detailState(of: user, in: state)
        }
        await store.receive(\.detail.presented.volumes.load) {
            $0.detail?.volumes.phase = .loading
        }
        await store.receive(\.detail.presented.volumes.volumesResponse.success) {
            $0.detail?.volumes.phase = .loaded
            $0.detail?.volumes.volumes = [projects]
        }
        #expect(volumeLoads.value == ["2"])
    }

    @Test
    func aVolumesLoadFailureIsShownInTheDetailBanner() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true),
            volumes: { _ in throw FilesClientError.server(statusCode: 500) }
        )

        await store.send(.detail(.presented(.tabChanged(.volumes)))) { $0.detail?.tab = .volumes }
        await store.receive(\.detail.presented.volumes.load) { $0.detail?.volumes.phase = .loading }
        await store.receive(\.detail.presented.volumes.volumesResponse.failure) {
            $0.detail?.volumes.phase = .failed(L10n.Error.server(500))
        }
        await store.receive(\.detail.presented.volumes.delegate.failed) {
            $0.detail?.failure = .init(operation: .removingVolume, message: L10n.Error.server(500))
        }
    }

    @Test
    func theVolumesTabLoadsLazilyOnlyWhenNothingIsLoaded() async {
        let store = makeStore(
            loadedState([makeUser(id: "2")], detail: "2", isVolumesEnabled: true),
            volumes: { [projects] _ in [projects] }
        )

        await store.send(.detail(.presented(.tabChanged(.security)))) { $0.detail?.tab = .security }
        #expect(volumeLoads.value.isEmpty)

        await store.send(.detail(.presented(.tabChanged(.volumes)))) { $0.detail?.tab = .volumes }
        await store.receive(\.detail.presented.volumes.load) { $0.detail?.volumes.phase = .loading }
        await store.receive(\.detail.presented.volumes.volumesResponse.success) {
            $0.detail?.volumes.phase = .loaded
            $0.detail?.volumes.volumes = [projects]
        }

        await store.send(.detail(.presented(.tabChanged(.security)))) { $0.detail?.tab = .security }
        await store.send(.detail(.presented(.tabChanged(.volumes)))) { $0.detail?.tab = .volumes }
        #expect(volumeLoads.value == ["2"])
    }

    @Test
    func theVolumesTabNeverLoadsWhenTheFeatureIsOff() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"), volumes: { _ in [] })

        await store.send(.detail(.presented(.tabChanged(.volumes)))) { $0.detail?.tab = .volumes }
        #expect(volumeLoads.value.isEmpty)
    }

    @Test
    func dismissingTheDetailDropsAVolumesLoadStillInFlight() async {
        let gate = AsyncGate()
        let user = makeUser(id: "2")
        let state = loadedState([user], isVolumesEnabled: true)
        let store = makeStore(state, volumes: { [projects] _ in
            try await gate.wait()
            return [projects]
        })

        await store.send(.userButtonTapped("2")) {
            $0.detail = detailState(of: user, in: state)
        }
        await store.receive(\.detail.presented.volumes.load) {
            $0.detail?.volumes.phase = .loading
        }
        await store.send(.detailDismissed) { $0.detail = nil }
        await store.finish()
    }

    @Test
    func dismissingTheDetailDropsAProfileSaveStillInFlight() async {
        let gate = AsyncGate()
        let unchanged = makeUser(id: "2")
        let store = makeStore(loadedState([unchanged], detail: "2"), updateUser: {
            try await gate.wait()
            return unchanged
        })

        await store.send(.detail(.presented(.binding(.set(\.editDisplayName, TestValue.renamed))))) {
            $0.detail?.editDisplayName = TestValue.renamed
        }
        await store.send(.detail(.presented(.saveProfileButtonTapped))) { $0.detail?.running.insert(.savingProfile) }
        await store.send(.detailDismissed) { $0.detail = nil }
        await store.finish()
        #expect(store.state.toast == nil)
    }

    @Test
    func tappingAnotherUserDropsAProfileSaveStillInFlight() async {
        let gate = AsyncGate()
        let first = makeUser(id: "2")
        let second = makeUser(id: "3")
        let state = loadedState([first, second], detail: "2")
        let store = makeStore(state, updateUser: {
            try await gate.wait()
            return first
        })

        await store.send(.detail(.presented(.binding(.set(\.editDisplayName, TestValue.renamed))))) {
            $0.detail?.editDisplayName = TestValue.renamed
        }
        await store.send(.detail(.presented(.saveProfileButtonTapped))) { $0.detail?.running.insert(.savingProfile) }
        await store.send(.userButtonTapped("3"))
        await store.receive(\.detail.presented.switchedTo) {
            $0.detail = detailState(of: second, in: state)
        }
        await store.finish()
        #expect(store.state.toast == nil)
    }

    @Test
    func dismissingTheDetailDropsAPendingGrantAdminConfirmation() async {
        let user = makeUser(id: "2")
        let store = makeStore(loadedState([user], detail: "2"))

        await store.send(.detail(.presented(.grantAdminButtonTapped))) { $0.detail?.userToGrantAdmin = user }
        await store.send(.detailDismissed) { $0.detail = nil }
    }

    @Test
    func volumeFieldWritesAreDroppedWhileNoSheetIsOpen() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"))

        await store.send(.detail(.presented(.volumes(.binding(.set(\.volumeLabel, "media"))))))
        await store.send(.detail(.presented(.volumes(.binding(.set(\.volumeAccessMode, .readonly))))))

        #expect(store.state.detail?.volumes.volumeLabel.isEmpty == true)
        #expect(store.state.detail?.volumes.volumeAccessMode == .readwrite)
    }
}
