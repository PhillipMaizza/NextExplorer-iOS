import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsVersionsPaneTests {
    private let serverURL = SettingsTestSupport.serverURL

    // MARK: Admin only

    @Test
    func aNonAdminCannotOpenTheVersionsList() async {
        let user = User.jdoeFixture
        let store = TestStore(initialState: SettingsFeature.State(serverURL: serverURL, user: user)) {
            SettingsFeature()
        }

        await store.send(.admin(.paneOpened(.versions)))
        #expect(store.state.admin.versionedFiles == nil)
    }

    @Test
    func anAdminOpensTheVersionsList() async {
        let admin = User(id: "a", username: TestUser.boss, email: nil, roles: [UserRole.admin])
        let store = TestStore(initialState: SettingsFeature.State(serverURL: serverURL, user: admin)) {
            SettingsFeature()
        }

        await store
            .send(.admin(.paneOpened(.versions))) {
                $0.admin.versionedFiles = VersionedFilesFeature.State(serverURL: serverURL)
            }
    }
}
