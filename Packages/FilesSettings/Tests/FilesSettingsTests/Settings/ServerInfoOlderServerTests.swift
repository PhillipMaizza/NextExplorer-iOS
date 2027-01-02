import ComposableArchitecture
import CoreModels
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerInfoOlderServerTests {
    private func state(version: ServerVersion?) -> ServerInfoFeature.State {
        let state = ServerInfoFeature.State(
            serverURL: SettingsTestSupport.serverURL,
            features: ServerFeatures(serverVersion: version),
            serverUsage: []
        )
        state.$branding.withLock { $0 = Branding() }
        return state
    }

    struct NoteCase: Sendable {
        let version: ServerVersion?
        let category: SettingsCategory
        let note: String?
    }

    @Test(arguments: [
        NoteCase(
            version: ServerVersion(3, 1, 0),
            category: .trash,
            note: L10n.Settings.serverNeeds("4.0.0")
        ),
        NoteCase(
            version: ServerVersion(3, 1, 0),
            category: .versions,
            note: L10n.Settings.serverNeeds("4.0.0")
        ),
        NoteCase(
            version: ServerVersion(3, 1, 0),
            category: .activity,
            note: L10n.Settings.serverNeeds("4.0.0")
        ),
        NoteCase(version: ServerVersion(3, 1, 0), category: .folderSize, note: nil),
        NoteCase(
            version: ServerVersion(2, 2, 7),
            category: .folderSize,
            note: L10n.Settings.serverNeeds("3.0.0")
        ),
        NoteCase(version: ServerVersion(3, 1, 0), category: .thumbnails, note: nil),
        NoteCase(version: ServerVersion(4, 0, 0), category: .trash, note: nil),
        NoteCase(version: nil, category: .trash, note: nil),
    ])
    func aPageNeedingANewerServerSaysSo(_ testCase: NoteCase) {
        let state = state(version: testCase.version)

        #expect(state.serverNote(for: testCase.category) == testCase.note)
    }

    @Test("Only a server that is too old gets the dot, and only on the Server page")
    func theDotIsOnTheServerRows() {
        let old = state(version: ServerVersion(3, 1, 0))
        #expect(old.showsOlderServerDot(on: .serverInfo))
        #expect(!old.showsOlderServerDot(on: .branding))
        #expect(!old.showsOlderServerDot(on: .trash))

        #expect(!state(version: ServerVersion(4, 0, 1)).showsOlderServerDot(on: .serverInfo))
        #expect(!state(version: nil).showsOlderServerDot(on: .serverInfo))
    }

    @Test("The page lists everything a 3.1.0 server lacks, in the app's order, and the version it reports")
    func theListAndTheVersion() {
        let state = state(version: ServerVersion(3, 1, 0))

        #expect(state.missingFeatures == [.trash, .fileVersions, .archives, .activityLog])
        #expect(state.serverVersion?.description == "3.1.0")
        #expect(state.serverAddress == TestHost.server)
    }

    @Test("The read only Server page is for every account, and Branding is the admins' page")
    func theServerPageIsForEveryone() {
        #expect(SettingsCategory.visibleToEveryone.contains(.serverInfo))
        #expect(!SettingsCategory.visibleToEveryone.contains(.branding))
        #expect(SettingsCategory.admin.contains(.branding))
        #expect(!SettingsCategory.admin.contains(.serverInfo))
    }
}
