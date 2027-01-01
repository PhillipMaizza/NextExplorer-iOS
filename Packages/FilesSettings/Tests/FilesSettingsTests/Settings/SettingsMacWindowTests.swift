import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsMacWindowTests: SettingsFeatureTestSupport {
    private func state(user: User, category: SettingsCategory, isThumbnailsDirty: Bool = false) -> SettingsFeature
        .State
    {
        var state = makeState(user: user)
        state.$macCategory.withLock { $0 = category }
        if isThumbnailsDirty {
            let loaded = ThumbnailSettings(isEnabled: true, size: 200, quality: 70, concurrency: 10)
            var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
            thumbnails.form.loaded = loaded
            thumbnails.form.draft = loaded
            thumbnails.form.draft.size = 256
            state.admin.thumbnailSettings = thumbnails
        }
        return state
    }

    @Test(arguments: [
        (SettingsCategory.thumbnails, false, SettingsCategory.appearance),
        (SettingsCategory.thumbnails, true, SettingsCategory.thumbnails),
        (SettingsCategory.apiTokens, false, SettingsCategory.apiTokens),
        (SettingsCategory.apiTokens, true, SettingsCategory.apiTokens)
    ])
    func nonAdminNeverLandsOnAnAdminCategory(stored: SettingsCategory, isAdmin: Bool, shown: SettingsCategory) {
        let state = state(user: isAdmin ? admin : user, category: stored)
        #expect(state.visibleMacCategory == shown)
    }

    @Test
    func selectingACategoryShowsItWhenNothingIsUnsaved() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails))

        await store.send(.macCategorySelected(.files)) { $0.$macCategory.withLock { $0 = .files } }
        await store.send(.macCategorySelected(.files))
    }

    @Test
    func selectingAwayFromUnsavedEditsAsksAndKeepEditingStays() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails, isThumbnailsDirty: true))

        await store.send(.macCategorySelected(.files)) { $0.pendingSelection = .files }
        await store.send(.selectionDiscardCancelled) { $0.pendingSelection = nil }
        #expect(store.state.macCategory == .thumbnails)
    }

    @Test
    func discardOpensTheAskedCategory() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails, isThumbnailsDirty: true))

        await store.send(.macCategorySelected(.files)) { $0.pendingSelection = .files }
        await store.send(.selectionDiscardConfirmed) {
            $0.pendingSelection = nil
            $0.$macCategory.withLock { $0 = .files }
        }
        await store.send(.selectionDiscardConfirmed)
    }

    @Test
    func anAccountThatBecomesAdminOpensTheStoredPaneOfAnOpenWindow() async {
        let promoted = User(id: user.id, username: user.username, email: user.email, roles: [UserRole.admin])
        var state = state(user: user, category: .thumbnails)
        state.windowOwnerAccountID = state.accountID
        let store = makeStore(state: state)

        await store.send(.userChanged(promoted)) { $0.user = promoted }
        await store.receive(\.admin.userChanged) {
            $0.admin.isAdmin = true
            $0.admin.userID = promoted.id
        }
        await store.receive(\.admin.paneOpened) { $0.admin.open(.thumbnails) }
    }

    @Test
    func anAccountThatBecomesAdminOpensNothingWithoutAMacWindow() async {
        let promoted = User(id: user.id, username: user.username, email: user.email, roles: [UserRole.admin])
        let store = makeStore(state: state(user: user, category: .thumbnails))

        await store.send(.userChanged(promoted)) { $0.user = promoted }
        await store.receive(\.admin.userChanged) {
            $0.admin.isAdmin = true
            $0.admin.userID = promoted.id
        }
    }

    @Test
    func leavingAnAdminPaneReleasesIt() async {
        let store = makeStore(state: state(user: admin, category: .files, isThumbnailsDirty: true))

        await store.send(.categoryLeft(.thumbnails))
        await store.receive(\.admin.paneLeft) { $0.admin.thumbnailSettings = nil }
    }

    @Test
    func leavingTheAPITokensPaneDismissesIt() async {
        var tokens = state(user: user, category: .apiTokens)
        tokens.security.apiTokens = APITokensFeature.State(serverURL: serverURL)
        let store = makeStore(state: tokens)

        await store.send(.categoryLeft(.apiTokens))
        await store.receive(\.security.apiTokens.dismiss) { $0.security.apiTokens = nil }
    }

    @Test
    func leavingACategoryWithNothingToReleaseDoesNothing() async {
        let store = makeStore(state: state(user: user, category: .files))

        await store.send(.categoryLeft(.files))
    }

    @Test
    func closingTheWindowReleasesThePaneUnlessItHasUnsavedEditsOrTheAccountChanged() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails))

        await store.send(.macWindowAppeared) { $0.windowOwnerAccountID = $0.accountID }
        await store.receive(\.admin.paneOpened) {
            $0.admin.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: serverURL)
        }
        await store.send(.macWindowDisappeared)
        await store.receive(\.admin.paneLeft) { $0.admin.thumbnailSettings = nil }

        let dirty = makeStore(state: state(user: admin, category: .thumbnails, isThumbnailsDirty: true))
        await dirty.send(.macWindowAppeared) { $0.windowOwnerAccountID = $0.accountID }
        await dirty.send(.macWindowDisappeared)

        var elsewhere = state(user: admin, category: .thumbnails)
        elsewhere.windowOwnerAccountID = TestValue.other
        let switched = makeStore(state: elsewhere)
        await switched.send(.macWindowDisappeared)
    }

    @Test
    func selectingAnAdminCategoryOpensItsPane() async {
        let store = makeStore(state: state(user: admin, category: .files))

        await store.send(.macCategorySelected(.thumbnails)) { $0.$macCategory.withLock { $0 = .thumbnails } }
        await store.receive(\.admin.paneOpened) {
            $0.admin.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: serverURL)
        }
    }

    @Test
    func selectingTheAPITokensCategoryOpensTheTokens() async {
        let store = makeStore(state: state(user: user, category: .files))

        await store.send(.macCategorySelected(.apiTokens)) { $0.$macCategory.withLock { $0 = .apiTokens } }
        await store.receive(\.security.apiTokensButtonTapped) {
            $0.security.apiTokens = APITokensFeature.State(
                serverURL: serverURL,
                isPasswordRequired: $0.security.passwordStatus != .absent
            )
        }
    }

    @Test
    func discardingOpensThePaneOfTheAskedCategory() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails, isThumbnailsDirty: true))

        await store.send(.macCategorySelected(.trash)) { $0.pendingSelection = .trash }
        await store.send(.selectionDiscardConfirmed) {
            $0.pendingSelection = nil
            $0.$macCategory.withLock { $0 = .trash }
        }
        await store.receive(\.admin.paneOpened) {
            $0.admin.trashSettings = TrashSettingsFeature.State(serverURL: serverURL)
        }
    }

    @Test
    func restoringTheWindowOnAnOpenPaneLeavesItsEditsAlone() async {
        let store = makeStore(state: state(user: admin, category: .thumbnails, isThumbnailsDirty: true))

        await store.send(.macWindowAppeared) { $0.windowOwnerAccountID = $0.accountID }
    }

    @Test
    func restoringTheWindowOnAnAdminCategoryAsANonAdminOpensNothing() async {
        let store = makeStore(state: state(user: user, category: .thumbnails))

        await store.send(.macWindowAppeared) { $0.windowOwnerAccountID = $0.accountID }
    }

    @Test("Save before leaving saves first and then goes back or opens the asked page")
    func savingBeforeLeaving() async {
        var state = state(user: admin, category: .thumbnails, isThumbnailsDirty: true)
        state.categoryPath = [.thumbnails]
        state.prompt = .discardChanges
        let store = makeStore(state: state)
        store.dependencies.filesClient.updateThumbnailSettings = { _, draft in draft }
        await store.send(.leaveSaveConfirmed(.thumbnails)) {
            $0.prompt = nil
            $0.savingBeforeLeaving = .back(from: .thumbnails)
        }
        await store.receive(\.admin.thumbnailSettings.saveButtonTapped) {
            $0.admin.thumbnailSettings?.form.saving()
        }
        await store.receive(\.admin.thumbnailSettings.saveResponse.success) {
            $0.savingBeforeLeaving = nil
            if let draft = $0.admin.thumbnailSettings?.form.draft {
                $0.admin.thumbnailSettings?.form.saved(draft)
            }
        }
        await store.receive(\.admin.thumbnailSettings.delegate) {
            $0.admin.savedToast = DSToastNotice(L10n.Settings.changesSaved, after: nil)
        }
        await store.receive(\.categoryPathChanged) {
            $0.categoryPath = []
        }
    }

    @Test("A save that fails keeps the page open with the edits")
    func aFailedSaveStays() async {
        var state = state(user: admin, category: .thumbnails, isThumbnailsDirty: true)
        state.pendingSelection = .files
        let store = makeStore(state: state)
        store.dependencies.filesClient.updateThumbnailSettings = { _, _ in throw FilesClientError.timedOut }
        await store.send(.selectionSaveConfirmed) {
            $0.pendingSelection = nil
            $0.savingBeforeLeaving = .open(.files, from: .thumbnails)
        }
        await store.receive(\.admin.thumbnailSettings.saveButtonTapped) {
            $0.admin.thumbnailSettings?.form.saving()
        }
        await store.receive(\.admin.thumbnailSettings.saveResponse.failure) {
            $0.savingBeforeLeaving = nil
            $0.admin.thumbnailSettings?.form.saveFailed(FilesClientError.timedOut.userMessage)
        }
        #expect(store.state.macCategory == .thumbnails)
        #expect(store.state.hasUnsavedChanges(inCategory: .thumbnails))
    }
}
