import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsPagesTests {
    private let user = User(id: "1", username: TestUser.jane, email: nil, roles: [])

    @Test
    func offlineEarnsAPageOnlyOnceSomethingIsDownloaded() {
        var state = SettingsFeature.State(serverURL: SettingsTestSupport.serverURL, user: user)
        state.offline.offlineSize = 0
        #expect(!state.isOfflineOnItsOwnPage)
        state.$offlineProgress.withLock { $0.phase = .preparing }
        #expect(state.isOfflineOnItsOwnPage, "a run in progress shows on the page")
        state.$offlineProgress.withLock { $0.phase = .idle }
        state.offline.offlineSize = 1024
        #expect(state.isOfflineOnItsOwnPage)
    }
}
