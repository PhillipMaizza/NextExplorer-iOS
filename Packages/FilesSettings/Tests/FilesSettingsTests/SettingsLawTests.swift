import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesSettings
import FilesSupportTestSupport
import Foundation
import Localization
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsLawTests {
    @Test(arguments: [
        ReloadLaw<OfflineSelectionFeature>(
            \.itemsResponse,
            state: OfflineSelectionFeature.State(serverURL: TestHost.serverURL),
            load: .retryButtonTapped,
            shows: L10n.Offline.selectionLoadFailed
        ) { values, held in
            values.filesClient.browse = { _, _ in
                try await held()
                return BrowseResult(items: [], access: BrowseTestSupport.fullAccess, path: "")
            }
        },
    ])
    func offlineSelection(_ law: ReloadLaw<OfflineSelectionFeature>) async {
        await law.check(OfflineSelectionFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<FilePreferencesFeature>(
            \.preferencesResponse,
            state: FilePreferencesFeature.State(serverURL: TestHost.serverURL, accountID: ""),
            load: .loadPreferences
        ) { values, held in
            values.filesClient.fetchPreferences = { _ in
                try await held()
                return UserPreferences()
            }
        },
    ])
    func preferences(_ law: ReloadLaw<FilePreferencesFeature>) async {
        await law.check(FilePreferencesFeature(), failure: LawError.refused)
    }
}
