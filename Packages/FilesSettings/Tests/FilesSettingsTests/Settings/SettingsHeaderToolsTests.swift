import ComposableArchitecture
import CoreModels
@testable import FilesServerSettings
@testable import FilesSettings
import Foundation
import Localization
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsHeaderToolsTests {
    private let serverURL = TestHost.serverURL

    private func settings(_ mutate: (inout SettingsFeature.State) -> Void = { _ in }) -> SettingsFeature.State {
        var state = SettingsFeature.State.preview
        mutate(&state)
        return state
    }

    private nonisolated static let toollessCategories: [SettingsCategory] = [
        .appearance, .files, .folders, .storage, .serverTools, .versions, .about,
    ]

    private nonisolated static let paneCategories: [SettingsCategory] = [
        .apiTokens, .branding, .thumbnails, .accessRules, .uploads, .ffmpeg,
        .searchIndex, .folderSize, .activity, .users, .trash,
    ]

    @Test(
        "A category without a pane tool, or whose pane is not open, has none",
        arguments: toollessCategories + paneCategories
    )
    func aCategoryWithoutAnOpenPaneToolHasNone(_ category: SettingsCategory) {
        #expect(settings().headerTools(for: category) == .none)
    }

    @Test
    func addAccountListsTheServersAndFollowsSigningOut() {
        let idle = settings()
        #expect(idle.headerTools(for: .accounts) == .addAccount(servers: idle.accountRows.servers, isDisabled: false))

        let leaving = settings { $0.account.accountChange = .signingOut }
        #expect(leaving.headerTools(for: .accounts) == .addAccount(
            servers: leaving.accountRows.servers,
            isDisabled: true
        ))
    }

    @Test
    func newTokenIsEnabledOnlyWhenLoadedBelowTheLimitAndIdle() {
        let loading = settings { $0.security.apiTokens = APITokensFeature.State(serverURL: serverURL) }
        #expect(loading.headerTools(for: .apiTokens) == .newToken(isDisabled: true))

        let loaded = settings { $0.security.apiTokens = APITokensFeature.State(serverURL: serverURL, phase: .loaded) }
        #expect(loaded.headerTools(for: .apiTokens) == .newToken(isDisabled: false))

        let working = settings {
            var tokens = APITokensFeature.State(serverURL: serverURL, phase: .loaded)
            tokens.isWorking = true
            $0.security.apiTokens = tokens
        }
        #expect(working.headerTools(for: .apiTokens) == .newToken(isDisabled: true))

        let full = settings {
            let tokens = (0 ..< APITokenLimits.maxTokensPerAccount).map {
                APIToken(id: "\($0)", name: TestValue.report, scope: .read, createdAt: "")
            }
            $0.security.apiTokens = APITokensFeature.State(serverURL: serverURL, phase: .loaded, tokens: tokens)
        }
        #expect(full.headerTools(for: .apiTokens) == .newToken(isDisabled: true))
    }

    @Test
    func createUserShowsOnceTheUserListIsOpen() {
        let state = settings {
            $0.admin.userManagement = UserManagementFeature.State(serverURL: serverURL, currentUserID: TestID.name())
        }
        #expect(state.headerTools(for: .users) == .createUser)
    }

    @Test(
        "On iPad an empty or failed user list has no Create button in the header, the Mac keeps it",
        arguments: [
            (DataPhase.loading, SettingsHeaderTools.createUser),
            (.loaded, .none),
            (.failed(L10n.Error.offline), .none),
        ]
    )
    func createUserFollowsTheUserListOnIPad(phase: DataPhase, onIPad: SettingsHeaderTools) {
        var users = UserManagementFeature.State(serverURL: serverURL, currentUserID: TestID.name())
        users.phase = phase
        let state = settings { $0.admin.userManagement = users }

        #expect(state.headerTools(for: .users, on: .pad) == onIPad)
        #expect(state.headerTools(for: .users, on: .mac) == .createUser)
    }

    @Test("iPad edits rules in a dialog, so its header only adds one")
    func accessRulesOnlyAddARuleOnIPad() {
        var rules = AccessRulesFeature.State(serverURL: serverURL)
        func tools() -> SettingsHeaderTools {
            settings { $0.admin.accessRules = rules }.headerTools(for: .accessRules, on: .pad)
        }
        #expect(tools() == .newAccessRule(isDisabled: true))

        rules.loaded = []
        #expect(tools() == .none)

        let rule = AccessRule(id: "1", path: TestPath.documentsWork, isRecursive: true, permission: .readOnly)
        rules.loaded = [rule]
        rules.drafts = [rule]
        #expect(tools() == .newAccessRule(isDisabled: false))

        rules.phase = .saving
        #expect(tools() == .newAccessRule(isDisabled: true))

        rules.phase = .unavailable
        #expect(tools() == .none)
    }

    @Test
    func serverSaveFollowsTheNameDraft() {
        let branding = Branding(appName: "Explorer", appLogoUrl: Branding.defaultLogoPath)
        var details = ServerDetailsFeature.State(serverURL: serverURL, branding: branding)
        let clean = settings { $0.admin.serverDetails = details }
        #expect(clean.headerTools(for: .branding) == .save(.init(
            title: L10n.ServerDetails.updateButton, isSaving: false, isEnabled: false, tap: .serverSave
        )))

        details.nameDraft = "Rivendell"
        let edited = settings { $0.admin.serverDetails = details }
        #expect(edited.headerTools(for: .branding) == .save(.init(
            title: L10n.ServerDetails.updateButton, isSaving: false, isEnabled: true, tap: .serverSave
        )))
    }

    @Test
    func singleSaveToolsHideWhenTheServerHasNoSuchPaneAndShowOtherwise() {
        var thumbnails = ThumbnailSettingsFeature.State(serverURL: serverURL)
        var uploads = UploadSettingsFeature.State(serverURL: serverURL)
        var ffmpeg = FFmpegSettingsFeature.State(serverURL: serverURL)

        let ready = settings {
            $0.admin.thumbnailSettings = thumbnails
            $0.admin.uploadSettings = uploads
            $0.admin.ffmpegSettings = ffmpeg
        }
        #expect(ready.headerTools(for: .thumbnails) == .save(.init(
            title: L10n.ThumbnailSettings.saveButton, isSaving: false, isEnabled: false, tap: .thumbnailsSave
        )))
        #expect(ready.headerTools(for: .uploads) == .save(.init(
            title: L10n.UploadSettings.saveButton, isSaving: false, isEnabled: false, tap: .uploadsSave
        )))
        #expect(ready.headerTools(for: .ffmpeg) == .save(.init(
            title: L10n.FfmpegSettings.saveButton, isSaving: false, isEnabled: false, tap: .ffmpegSave
        )))

        thumbnails.form.phase = .unavailable
        uploads.form.phase = .unavailable
        ffmpeg.form.phase = .unavailable
        let unavailable = settings {
            $0.admin.thumbnailSettings = thumbnails
            $0.admin.uploadSettings = uploads
            $0.admin.ffmpegSettings = ffmpeg
        }
        #expect(unavailable.headerTools(for: .thumbnails) == .none)
        #expect(unavailable.headerTools(for: .uploads) == .none)
        #expect(unavailable.headerTools(for: .ffmpeg) == .none)
    }

    @Test
    func accessRulesPairAddRuleWithSaveAndLockBothWhileSaving() {
        var rules = AccessRulesFeature.State(serverURL: serverURL)
        rules.loaded = []
        #expect(settings { $0.admin.accessRules = rules }.headerTools(for: .accessRules, on: .mac) == .none)
        let rule = AccessRule(id: "1", path: TestPath.documentsWork, isRecursive: true, permission: .readOnly)
        rules.loaded = [rule]
        rules.drafts = [rule]
        let idle = settings { $0.admin.accessRules = rules }
        #expect(idle.headerTools(for: .accessRules, on: .mac) == .buttonAndSave(
            .init(title: L10n.AccessRules.addRule, isDisabled: false, tap: .addAccessRule),
            .init(title: L10n.AccessRules.saveButton, isSaving: false, isEnabled: false, tap: .accessRulesSave)
        ))

        rules.phase = .saving
        let saving = settings { $0.admin.accessRules = rules }
        #expect(saving.headerTools(for: .accessRules, on: .mac) == .buttonAndSave(
            .init(title: L10n.AccessRules.addRule, isDisabled: true, tap: .addAccessRule),
            .init(title: L10n.AccessRules.saveButton, isSaving: true, isEnabled: false, tap: .accessRulesSave)
        ))

        rules.phase = .unavailable
        #expect(settings { $0.admin.accessRules = rules }.headerTools(for: .accessRules, on: .mac) == .none)
    }

    @Test("No rule can be added before the server's rules are known")
    func addRuleWaitsForTheLoadedRules() {
        let loading = settings { $0.admin.accessRules = AccessRulesFeature.State(serverURL: serverURL) }

        #expect(loading.headerTools(for: .accessRules, on: .mac) == .buttonAndSave(
            .init(title: L10n.AccessRules.addRule, isDisabled: true, tap: .addAccessRule),
            .init(title: L10n.AccessRules.saveButton, isSaving: false, isEnabled: false, tap: .accessRulesSave)
        ))
    }

    @Test
    func excludedPathPanesLockDiscardWhileCleanOrSaving() {
        var search = SearchIndexSettingsFeature.State(serverURL: serverURL)
        var sizes = FolderSizeSettingsFeature.State(serverURL: serverURL)
        let clean = settings {
            $0.admin.searchIndexSettings = search
            $0.admin.folderSizeSettings = sizes
        }
        #expect(clean.headerTools(for: .searchIndex) == .buttonAndSave(
            .init(title: L10n.SearchIndexSettings.discardButton, isDisabled: true, tap: .searchIndexDiscard),
            .init(title: L10n.SearchIndexSettings.saveButton, isSaving: false, isEnabled: false, tap: .searchIndexSave)
        ))
        #expect(clean.headerTools(for: .folderSize) == .buttonAndSave(
            .init(title: L10n.FolderSizeSettings.discardButton, isDisabled: true, tap: .folderSizeDiscard),
            .init(title: L10n.FolderSizeSettings.saveButton, isSaving: false, isEnabled: false, tap: .folderSizeSave)
        ))

        search.phase = .saving
        sizes.phase = .unavailable
        let mixed = settings {
            $0.admin.searchIndexSettings = search
            $0.admin.folderSizeSettings = sizes
        }
        #expect(mixed.headerTools(for: .folderSize) == .none)
        #expect(mixed.headerTools(for: .searchIndex) == .buttonAndSave(
            .init(title: L10n.SearchIndexSettings.discardButton, isDisabled: true, tap: .searchIndexDiscard),
            .init(title: L10n.SearchIndexSettings.saveButton, isSaving: true, isEnabled: false, tap: .searchIndexSave)
        ))
    }

    @Test
    func activityKeepsOnlySaveInTheHeader() {
        var log = ActivityLogFeature.State(serverURL: serverURL)
        #expect(settings { $0.admin.activityLog = log }.headerTools(for: .activity) == .save(.init(
            title: L10n.ActivityLog.saveButton,
            isSaving: false,
            isEnabled: false,
            tap: .activitySave
        )))

        log.phase = .failed(TestFailure.offline)
        #expect(settings { $0.admin.activityLog = log }.headerTools(for: .activity) == .none)

        log.phase = .idle
        log.settingsStatus = .unavailable
        #expect(settings { $0.admin.activityLog = log }.headerTools(for: .activity) == .none)
    }

    @Test
    func trashMaintenanceShowsASpinnerAndLocksWhileItRuns() {
        var trash = TrashSettingsFeature.State(serverURL: serverURL)
        let noZones = settings { $0.admin.trashSettings = trash }
        guard case let .buttonAndSave(idle, save) = noZones.headerTools(for: .trash) else {
            Issue.record("expected the maintenance and save pair")
            return
        }
        #expect(idle.title == L10n.TrashSettings.runMaintenance)
        #expect(idle.isDisabled)
        #expect(!idle.isRunning)
        #expect(save.title == L10n.TrashSettings.saveButton)
        #expect(save.tap == .trashSave)

        trash.running = [.maintaining]
        guard case let .buttonAndSave(running, _) = settings({ $0.admin.trashSettings = trash })
            .headerTools(for: .trash)
        else {
            Issue.record("expected the maintenance and save pair")
            return
        }
        #expect(running.isRunning)
        #expect(running.isDisabled)
        #expect(running.tap == .trashMaintenance)
    }

    @Test
    func everyTapReachesItsPaneThroughThePresentedAction() {
        #expect(SettingsHeaderTap.newToken.action.is(\.security.apiTokens.presented.newTokenButtonTapped))
        #expect(SettingsHeaderTap.serverSave.action.is(\.admin.serverDetails.presented.updateButtonTapped))
        #expect(SettingsHeaderTap.thumbnailsSave.action.is(\.admin.thumbnailSettings.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.addAccessRule.action.is(\.admin.accessRules.presented.addRuleButtonTapped))
        #expect(SettingsHeaderTap.accessRulesSave.action.is(\.admin.accessRules.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.uploadsSave.action.is(\.admin.uploadSettings.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.ffmpegSave.action.is(\.admin.ffmpegSettings.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.searchIndexDiscard.action
            .is(\.admin.searchIndexSettings.presented.discardButtonTapped))
        #expect(SettingsHeaderTap.searchIndexSave.action.is(\.admin.searchIndexSettings.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.folderSizeDiscard.action.is(\.admin.folderSizeSettings.presented.discardButtonTapped))
        #expect(SettingsHeaderTap.folderSizeSave.action.is(\.admin.folderSizeSettings.presented.saveButtonTapped))
        #expect(SettingsHeaderTap.activitySave.action.is(\.admin.activityLog.presented.saveSettingsButtonTapped))
        #expect(SettingsHeaderTap.createUser.action.is(\.admin.userManagement.presented.createUserButtonTapped))
        #expect(SettingsHeaderTap.trashMaintenance.action.is(\.admin.trashSettings.presented.maintenanceButtonTapped))
        #expect(SettingsHeaderTap.trashSave.action.is(\.admin.trashSettings.presented.saveButtonTapped))
    }
}
