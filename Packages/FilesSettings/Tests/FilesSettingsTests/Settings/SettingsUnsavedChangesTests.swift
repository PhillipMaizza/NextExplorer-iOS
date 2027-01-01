import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Testing
import TestUtils

@MainActor
struct SettingsUnsavedChangesTests: SettingsFeatureTestSupport {
    @Test("An admin pane reports unsaved changes only once its draft differs from what loaded")
    func unsavedChangesFollowTheDraft() {
        let loaded = ThumbnailSettings(isEnabled: true, size: 200, quality: 70, concurrency: 10)
        var state = makeState()
        #expect(!state.hasUnsavedChanges(in: .thumbnails))

        var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
        thumbnails.form.loaded = loaded
        thumbnails.form.draft = loaded
        state.admin.thumbnailSettings = thumbnails
        #expect(!state.hasUnsavedChanges(in: .thumbnails))

        state.admin.thumbnailSettings?.form.draft.size = 256
        #expect(state.hasUnsavedChanges(in: .thumbnails))
        #expect(!state.hasUnsavedChanges(in: .uploads))
        #expect(!state.hasUnsavedChanges(in: .users))
    }

    @Test("Switching account with unsaved admin edits asks first; Keep Editing stays, Discard switches")
    func switchWithUnsavedEditsAsks() async {
        let loaded = ThumbnailSettings(isEnabled: true, size: 200, quality: 70, concurrency: 10)
        var state = makeState()
        var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
        thumbnails.form.loaded = loaded
        thumbnails.form.draft = loaded
        thumbnails.form.draft.size = 256
        state.admin.thumbnailSettings = thumbnails
        let store = makeStore(state: state)

        await store.send(.account(.switchAccountButtonTapped(TestValue.other)))
        await store.receive(\.account.delegate)
        await store.receive(\.account.switchDiscardPrompted) { $0.account.accountPendingSwitch = TestValue.other }
        await store.send(.account(.switchDiscardingChangesCancelled)) { $0.account.accountPendingSwitch = nil }
        await store.send(.account(.switchAccountButtonTapped(TestValue.other)))
        await store.receive(\.account.delegate)
        await store.receive(\.account.switchDiscardPrompted) { $0.account.accountPendingSwitch = TestValue.other }
        await store.send(.account(.switchDiscardingChangesConfirmed)) { $0.account.accountPendingSwitch = nil }
        await store.receive(\.account.delegate)
        await store.receive(\.delegate, .switchAccount(TestValue.other))
    }

    @Test("A half edited user profile counts as unsaved, so switching account asks first")
    func userProfileEditIsUnsaved() async {
        var users = UserManagementFeature.State(serverURL: serverURL, currentUserID: "1")
        let jane = User(id: "2", username: TestUser.jdoe, email: TestUser.janeEmail, displayName: TestUser.janeName)
        users.users = [jane]
        users.detail = UserDetailFeature.State(
            serverURL: serverURL,
            user: jane,
            otherUsers: [],
            isOwnAccount: false
        )
        var state = makeState()
        state.admin.userManagement = users
        #expect(!state.hasUnsavedChanges(in: .users))

        state.admin.userManagement?.detail?.editDisplayName = "Jane Dirty"
        #expect(state.hasUnsavedChanges(in: .users))
        let store = makeStore(state: state)
        await store.send(.account(.switchAccountButtonTapped(TestValue.other)))
        await store.receive(\.account.delegate)
        await store.receive(\.account.switchDiscardPrompted) { $0.account.accountPendingSwitch = TestValue.other }
    }
}
