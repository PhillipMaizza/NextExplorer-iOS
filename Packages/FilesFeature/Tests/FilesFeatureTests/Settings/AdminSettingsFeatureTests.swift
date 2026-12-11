import ComposableArchitecture
import CoreModels
@testable import FilesFeature
import Foundation
import Localization
import Testing

@Suite(.isolatedDependencies)
@MainActor
struct AdminSettingsFeatureTests {
    typealias Pane = SettingsFeature.AdminPane

    private let serverURL = SettingsTestSupport.serverURL

    private func makeStore(isAdmin: Bool = true) -> TestStoreOf<AdminSettingsFeature> {
        let state = AdminSettingsFeature.State(
            serverURL: serverURL,
            isAdmin: isAdmin,
            userID: "1"
        )
        state.$branding.withLock { $0 = Branding() }
        return TestStore(initialState: state) { AdminSettingsFeature() }
    }

    private func isOpen(_ state: AdminSettingsFeature.State, _ pane: Pane) -> Bool {
        switch pane {
        case .server: state.serverDetails != nil
        case .users: state.userManagement != nil
        case .thumbnails: state.thumbnailSettings != nil
        case .accessRules: state.accessRules != nil
        case .uploads: state.uploadSettings != nil
        case .searchIndex: state.searchIndexSettings != nil
        case .folderSize: state.folderSizeSettings != nil
        case .ffmpeg: state.ffmpegSettings != nil
        case .activity: state.activityLog != nil
        case .trash: state.trashSettings != nil
        case .versions: state.versionedFiles != nil
        case .serverTools: state.serverTools != nil
        }
    }

    @Test(arguments: Pane.allCases)
    func anAdminOpensEveryPaneAndLeavingReleasesIt(_ pane: Pane) async {
        let store = makeStore()

        await store.send(.paneOpened(pane)) { state in
            state.open(pane)
        }
        #expect(isOpen(store.state, pane))
        await store.send(.paneLeft(pane)) { state in
            state.close(pane)
        }
        #expect(!isOpen(store.state, pane))
    }

    @Test(arguments: Pane.allCases)
    func aNonAdminOpensNothingExceptTheUserList(_ pane: Pane) async {
        let store = makeStore(isAdmin: false)

        if pane == .users {
            await store.send(.paneOpened(pane)) { $0.open(pane) }
        } else {
            await store.send(.paneOpened(pane))
        }
    }

    @Test
    func theServerPaneCarriesTheSharedBranding() async {
        let store = makeStore()

        await store.send(.paneOpened(.server)) { $0.open(.server) }

        #expect(store.state.serverDetails?.branding == Branding())
    }

    @Test
    func savingASettingsPaneConfirmsItOnceThenTheToastClears() async {
        let store = makeStore()
        await store.send(.paneOpened(.thumbnails)) { $0.open(.thumbnails) }
        await store.send(.paneOpened(.accessRules)) { $0.open(.accessRules) }

        await store.send(.thumbnailSettings(.presented(.delegate(.saved)))) {
            $0.savedToast = L10n.Settings.changesSaved
        }
        await store.send(.savedToastShown) { $0.savedToast = nil }
        await store.send(.accessRules(.presented(.delegate(.saved)))) {
            $0.savedToast = L10n.Settings.changesSaved
        }
    }

    @Test
    func dismissingAPaneBySwipeClosesIt() async {
        let store = makeStore()
        await store.send(.paneOpened(.uploads)) { $0.open(.uploads) }

        await store.send(.uploadSettings(.dismiss)) { $0.uploadSettings = nil }
    }
}
