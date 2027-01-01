import ComposableArchitecture
import CoreModels
@testable import FilesFeature
@testable import FilesServerSettings
@testable import FilesSettings
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct MainTabUserChangeTests: MainTabTestSupport {
    private let boss = User(id: "admin-1", username: TestUser.boss, email: TestUser.bossEmail, roles: [UserRole.admin])

    @Test("A promoted user reaches Settings and its admin pages, and the admin flag every list reads")
    func promotedUserReachesTheChildren() async {
        let store = makeStore()
        store.state.$isAdmin.withLock { $0 = false }

        await store.send(.userChanged(boss)) { $0.$isAdmin.withLock { $0 = true } }
        await store.receive(\.settings.userChanged) { $0.settings.user = boss }
        await store.receive(\.settings.admin.userChanged) {
            $0.settings.admin.isAdmin = true
            $0.settings.admin.userID = boss.id
        }
    }

    @Test("A demoted user clears the admin flag again")
    func demotedUserClearsTheFlag() async {
        let store = makeStore(makeState {
            $0.settings.user = boss
            $0.settings.admin.isAdmin = true
            $0.settings.admin.userID = boss.id
        })
        store.state.$isAdmin.withLock { $0 = true }

        await store.send(.userChanged(user)) { $0.$isAdmin.withLock { $0 = false } }
        await store.receive(\.settings.userChanged) { $0.settings.user = user }
        await store.receive(\.settings.admin.userChanged) {
            $0.settings.admin.isAdmin = false
            $0.settings.admin.userID = user.id
        }
    }
}
