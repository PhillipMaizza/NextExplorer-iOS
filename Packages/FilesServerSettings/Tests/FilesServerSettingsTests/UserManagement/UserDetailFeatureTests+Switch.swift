import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import Foundation
import Localization
import Testing
import TestUtils

extension UserDetailFeatureTests {
    @Test
    func aListAnswerForAnotherUserIsIgnored() async {
        let store = makeStore(makeState())

        await store.send(.listAnswered(other, otherUsers: [user]))
    }

    @Test
    func switchingEndsTheFormsRequestsAndStartsTheNewUsersScreenOver() async {
        var state = makeState()
        state.tab = .security
        state.failure = .init(operation: .savingProfile, message: "x")
        state.editDisplayName = "Typed"
        state.running = [.savingProfile, .updatingRoles, .resettingSecurity]
        state.volumes.volumes = [UserVolume(id: "v1", userId: "2", label: "A", path: "/a", accessMode: .readwrite)]
        state.volumes.phase = .loaded
        let store = makeStore(state)

        await store.send(.switchedTo(other, otherUsers: [user], isOwnAccount: true)) {
            $0.user = other
            $0.otherUsers = [user]
            $0.isOwnAccount = true
            $0.tab = .profile
            $0.failure = nil
            $0.running = []
            $0.editDisplayName = "Joe"
            $0.editUsername = "joe"
            $0.editEmail = TestUser.joeEmail
            $0.volumes.userID = "3"
            $0.volumes.volumes = []
            $0.volumes.phase = .idle
        }
    }

    @Test
    func aListAnswerNeverOverwritesTheForm() async {
        let renamed = User(
            id: "2",
            username: "janet",
            email: TestUser.janeEmail,
            displayName: TestUser.janeName,
            roles: []
        )
        let store = makeStore(makeState())

        await store.send(.listAnswered(user, otherUsers: [])) { $0.otherUsers = [] }
        await store.send(.listAnswered(renamed, otherUsers: [])) { $0.user = renamed }
        #expect(store.state.editUsername == TestUser.jane)
        await store.send(.binding(.set(\.editDisplayName, "Draft"))) { $0.editDisplayName = "Draft" }
        await store.send(.listAnswered(user, otherUsers: [other])) {
            $0.user = user
            $0.otherUsers = [other]
        }
        #expect(store.state.editDisplayName == "Draft")
    }
}
