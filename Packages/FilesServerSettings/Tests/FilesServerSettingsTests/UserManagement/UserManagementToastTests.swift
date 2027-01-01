import ComposableArchitecture
@testable import FilesServerSettings
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementToastTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test("Dismissing the toast clears it")
    func dismissingTheToast() async {
        var state = loadedState([makeUser(id: "2")])
        state.toast = "Saved"
        let store = makeStore(state)

        await store.send(.toastDismissed) { $0.toast = nil }
    }
}
