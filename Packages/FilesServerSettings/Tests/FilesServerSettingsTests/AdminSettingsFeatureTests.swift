import ComposableArchitecture
import CoreModels
import DesignSystem
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct AdminSettingsFeatureTests {
    typealias Pane = AdminSettingsFeature.AdminPane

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
        case .branding: state.serverDetails != nil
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

    @Test("A pane with unsaved edits stays open behind another, as when an iPad window narrows to the phone layout")
    func openingAnotherPaneKeepsTheEdits() async {
        let store = makeStore()

        await store.send(.paneOpened(.branding)) { $0.open(.branding) }
        await store.send(.serverDetails(.presented(.nameChanged(TestUser.boss)))) {
            $0.serverDetails?.nameDraft = TestUser.boss
        }
        await store.send(.paneOpened(.users)) { $0.open(.users) }
        #expect(store.state.serverDetails?.isDirty == true)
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
    func aChangedUserDecidesWhichPanesOpenAndWhoseListShowsAsOwn() async {
        let store = makeStore(isAdmin: false)
        let admin = User(id: "9", username: TestUser.boss, email: nil, roles: [UserRole.admin])

        await store.send(.userChanged(admin)) {
            $0.isAdmin = true
            $0.userID = "9"
        }
        await store.send(.paneOpened(.branding)) { $0.open(.branding) }
        await store.send(.userChanged(admin))
    }

    @Test
    func theServerPaneCarriesTheSharedBranding() async {
        let store = makeStore()
        let shared = Branding(appName: TestValue.brandName)
        store.state.$branding.withLock { $0 = shared }

        await store.send(.paneOpened(.branding)) {
            $0.$branding.withLock { $0 = shared }
            $0.open(.branding)
        }

        #expect(store.state.serverDetails?.branding == shared)
    }

    @Test
    func savingASettingsPaneConfirmsItOnceThenTheToastClears() async {
        let store = makeStore()
        await store.send(.paneOpened(.thumbnails)) { $0.open(.thumbnails) }
        await store.send(.paneOpened(.accessRules)) { $0.open(.accessRules) }

        await store.send(.thumbnailSettings(.presented(.delegate(.saved)))) {
            $0.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.send(.savedToastDismissed) { $0.savedToast = nil }
        await store.send(.accessRules(.presented(.delegate(.saved)))) {
            $0.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
    }

    private func dismissAction(_ pane: Pane) -> AdminSettingsFeature.Action {
        switch pane {
        case .branding: .serverDetails(.dismiss)
        case .users: .userManagement(.dismiss)
        case .thumbnails: .thumbnailSettings(.dismiss)
        case .accessRules: .accessRules(.dismiss)
        case .uploads: .uploadSettings(.dismiss)
        case .searchIndex: .searchIndexSettings(.dismiss)
        case .folderSize: .folderSizeSettings(.dismiss)
        case .ffmpeg: .ffmpegSettings(.dismiss)
        case .activity: .activityLog(.dismiss)
        case .trash: .trashSettings(.dismiss)
        case .versions: .versionedFiles(.dismiss)
        case .serverTools: .serverTools(.dismiss)
        }
    }

    @Test(arguments: Pane.allCases)
    func dismissingAnyPaneBySwipeClosesIt(_ pane: Pane) async {
        let store = makeStore()
        await store.send(.paneOpened(pane)) { $0.open(pane) }

        await store.send(dismissAction(pane)) { $0.close(pane) }
    }

    @Test(arguments: [Pane.ffmpeg, .searchIndex, .folderSize])
    func savingThesePanesConfirmsIt(_ pane: Pane) async {
        let store = makeStore()
        await store.send(.paneOpened(pane)) { $0.open(pane) }

        let saved: AdminSettingsFeature.Action = switch pane {
        case .ffmpeg: .ffmpegSettings(.presented(.delegate(.saved)))
        case .searchIndex: .searchIndexSettings(.presented(.delegate(.saved)))
        default: .folderSizeSettings(.presented(.delegate(.saved)))
        }
        await store.send(saved) { $0.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1) }
    }

    @Test
    func savingTheActivityLogSettingsConfirmsIt() async {
        let store = makeStore()
        store.dependencies.filesClient.fetchActivity = { _, _, _ in ActivityPage(events: [], nextBefore: nil) }
        await store.send(.paneOpened(.activity)) { $0.open(.activity) }
        let saved = ActivitySettings(isEnabled: true, retentionDays: 30)

        await store.send(.activityLog(.presented(.saveSettingsResponse(.success(saved))))) {
            $0.activityLog?.loadedSettings = saved
            $0.activityLog?.draft.isEnabled = true
            $0.activityLog?.draft.retentionText = "30"
            $0.activityLog?.isLogEnabled = true
            $0.activityLog?.phase = .loading
        }
        await store.receive(\.activityLog.delegate) {
            $0.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.receive(\.activityLog.presented.pageResponse) {
            $0.activityLog?.phase = .loaded
            $0.activityLog?.isLogEnabled = false
        }
    }

    @Test
    func savingTheTrashSettingsConfirmsIt() async {
        let store = makeStore()
        store.dependencies.filesClient.fetchTrashZones = { _ in [] }
        store.dependencies.filesClient.listUsers = { _ in [] }
        await store.send(.paneOpened(.trash)) { $0.open(.trash) }

        await store.send(.trashSettings(.presented(.saveResponse(.success(
            TrashSettingsFeature.SavedSettings(trash: nil, versions: nil)
        ))))) {
            $0.trashSettings?.phase = .loaded
            $0.trashSettings?.zonesPhase = .loading
        }
        await store.receive(\.trashSettings.delegate) {
            $0.savedToast = DSToastNotice(L10n.Settings.changesSaved, serial: 1)
        }
        await store.receive(\.trashSettings.presented.zonesResponse.success) {
            $0.trashSettings?.zonesPhase = .loaded
        }
    }

    @Test("A failed save shows until it is dismissed, and offers to save again")
    func aFailedSaveCanBeDismissed() async {
        let loaded = ThumbnailSettings(isEnabled: true, size: 200, quality: 70, concurrency: 10)
        var state = AdminSettingsFeature.State(serverURL: serverURL, isAdmin: true, userID: "1")
        var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
        thumbnails.form.saved(loaded)
        thumbnails.form.edit { $0.size = 256 }
        thumbnails.form.saveFailed(TestFailure.serverDown)
        state.thumbnailSettings = thumbnails
        let store = TestStore(initialState: state) { AdminSettingsFeature() }

        #expect(store.state.saveFailure == AdminSaveFailure(
            message: TestFailure.serverDown,
            retry: .thumbnailSettings(.presented(.saveButtonTapped))
        ))
        await store.send(.saveFailureDismissed) { $0.dismissedSaveError = TestFailure.serverDown }
        #expect(store.state.saveFailure == nil)
    }

    @Test("A page with edits that could not reload says so and never offers to save")
    func aFailedReloadIsNotAFailedSave() {
        var state = AdminSettingsFeature.State(serverURL: serverURL, isAdmin: true, userID: "1")
        var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
        thumbnails.form.saved(ThumbnailSettings(isEnabled: true, size: 200, quality: 70, concurrency: 10))
        thumbnails.form.edit { $0.size = 256 }
        thumbnails.form.loadFailed(TestFailure.serverDown)
        state.thumbnailSettings = thumbnails

        #expect(thumbnails.form.failure?.title == L10n.Common.loadFailedTitle)
        #expect(state.saveFailure == AdminSaveFailure(message: TestFailure.serverDown, retry: nil))
    }

    @Test("The Activity log's settings error is a card only while the page itself could load", arguments: [
        (DataPhase.loaded, TestFailure.serverDown as String?),
        (.loading, nil),
        (.failed(TestFailure.serverDown), nil),
    ])
    func aPageThatCannotLoadRaisesNoCard(phase: DataPhase, message: String?) {
        var state = AdminSettingsFeature.State(serverURL: serverURL, isAdmin: true, userID: "1")
        var log = ActivityLogFeature.State(serverURL: serverURL)
        log.phase = phase
        log.settingsError = TestFailure.serverDown
        state.activityLog = log

        #expect(state.saveFailure?.message == message)
    }
}
