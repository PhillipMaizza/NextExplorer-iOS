import ComposableArchitecture
import DesignSystem
@testable import FilesServerSettings
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct UserManagementToastTests: UserManagementTestSupport {
    let calls = LockIsolated<[Call]>([])
    let listCalls = LockIsolated(0)
    let featureCalls = LockIsolated(0)
    let volumeLoads = LockIsolated<[String]>([])

    @Test("The same message while it is still up is a new toast")
    func repeatedMessageGetsANewSerial() async {
        let store = makeStore(loadedState([makeUser(id: "2")], detail: "2"))

        await store
            .send(.detail(.presented(.delegate(.toast("Saved"))))) { $0.toast = DSToastNotice("Saved", serial: 1) }
        await store
            .send(.detail(.presented(.delegate(.toast("Saved"))))) { $0.toast = DSToastNotice("Saved", serial: 2) }
        await store.send(.toastDismissed) { $0.toast = nil }
    }
}
