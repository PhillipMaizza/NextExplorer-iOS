import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementSheetDismissTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test("Dismissing the create sheet drops what was typed in it")
    func dismissingTheCreateSheetClearsIt() async {
        var state = loadedState([makeUser(id: "2")])
        state.createSheet = .init(takenUsernames: ["user1"], passwordEmails: [])
        let store = makeStore(state)

        await store.send(.createSheetDismissed) { $0.createSheet = nil }
    }

    @Test("Dismissing the password sheet drops the typed password")
    func dismissingThePasswordSheetClearsIt() async {
        var state = loadedState([makeUser(id: "2")])
        state.passwordSheet = .init(userID: "2", userLabel: TestUser.user2Name, hasExistingPassword: false)
        state.passwordSheet?.password = TestAccount.validPassword
        let store = makeStore(state)

        await store.send(.passwordSheetDismissed) { $0.passwordSheet = nil }
    }

    @Test("The sort sheet opens and dismisses back to hidden")
    func theSortSheetOpensAndDismisses() async {
        let store = makeStore(loadedState([makeUser(id: "2")]))

        await store.send(.sortSheetButtonTapped) { $0.sortSheet = .shown }
        await store.send(.sortSheetDismissed) { $0.sortSheet = .hidden }
    }
}
