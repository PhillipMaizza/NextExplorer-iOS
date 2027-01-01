import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

enum SettingsHeaderTap: Equatable {
    case newToken
    case serverSave
    case thumbnailsSave
    case addAccessRule
    case newAccessRule
    case accessRulesSave
    case uploadsSave
    case ffmpegSave
    case searchIndexDiscard
    case searchIndexSave
    case folderSizeDiscard
    case folderSizeSave
    case activitySave
    case createUser
    case trashMaintenance
    case trashSave

    var action: SettingsFeature.Action {
        switch self {
        case .newToken: .security(.apiTokens(.presented(.newTokenButtonTapped)))
        case .serverSave: .admin(.serverDetails(.presented(.updateButtonTapped)))
        case .thumbnailsSave: .admin(.thumbnailSettings(.presented(.saveButtonTapped)))
        case .addAccessRule: .admin(.accessRules(.presented(.addRuleButtonTapped)))
        case .newAccessRule: .admin(.accessRules(.presented(.newRuleButtonTapped)))
        case .accessRulesSave: .admin(.accessRules(.presented(.saveButtonTapped)))
        case .uploadsSave: .admin(.uploadSettings(.presented(.saveButtonTapped)))
        case .ffmpegSave: .admin(.ffmpegSettings(.presented(.saveButtonTapped)))
        case .searchIndexDiscard: .admin(.searchIndexSettings(.presented(.discardButtonTapped)))
        case .searchIndexSave: .admin(.searchIndexSettings(.presented(.saveButtonTapped)))
        case .folderSizeDiscard: .admin(.folderSizeSettings(.presented(.discardButtonTapped)))
        case .folderSizeSave: .admin(.folderSizeSettings(.presented(.saveButtonTapped)))
        case .activitySave: .admin(.activityLog(.presented(.saveSettingsButtonTapped)))
        case .createUser: .admin(.userManagement(.presented(.createUserButtonTapped)))
        case .trashMaintenance: .admin(.trashSettings(.presented(.maintenanceButtonTapped)))
        case .trashSave: .admin(.trashSettings(.presented(.saveButtonTapped)))
        }
    }

    var animation: Animation? {
        switch self {
        case .addAccessRule: DSMotion.listDiff
        case .newToken, .serverSave, .thumbnailsSave, .newAccessRule, .accessRulesSave, .uploadsSave, .ffmpegSave,
             .searchIndexDiscard, .searchIndexSave, .folderSizeDiscard, .folderSizeSave, .activitySave, .createUser,
             .trashMaintenance, .trashSave: nil
        }
    }
}

enum SettingsHost {
    case mac, pad

    static var current: SettingsHost {
        #if os(macOS)
            .mac
        #else
            .pad
        #endif
    }
}

enum SettingsHeaderTools: Equatable {
    case none
    case addAccount(servers: [AccountServer], isDisabled: Bool)
    case newToken(isDisabled: Bool)
    case newAccessRule(isDisabled: Bool)
    case createUser
    case save(SaveButton)
    case buttonAndSave(ToolButton, SaveButton)

    struct SaveButton: Equatable {
        let title: String
        let isSaving: Bool
        let isEnabled: Bool
        let tap: SettingsHeaderTap
    }

    struct ToolButton: Equatable {
        let title: String
        let isDisabled: Bool
        var isRunning = false
        let tap: SettingsHeaderTap
    }
}

extension SettingsFeature.State {
    func saveButton(for category: SettingsCategory) -> SettingsHeaderTools.SaveButton? {
        switch headerTools(for: category) {
        case let .save(button), let .buttonAndSave(_, button): button
        case .none, .addAccount, .newToken, .newAccessRule, .createUser: nil
        }
    }

    func headerTools(for category: SettingsCategory, on host: SettingsHost = .current) -> SettingsHeaderTools {
        switch category {
        case .accounts: .addAccount(servers: accountRows.servers, isDisabled: account.isSigningOut)
        case .apiTokens: newTokenTools
        case .branding: serverDetailsTools
        case .thumbnails: thumbnailTools
        case .accessRules: accessRuleTools(on: host)
        case .uploads: uploadTools
        case .ffmpeg: ffmpegTools
        case .searchIndex: searchIndexTools
        case .folderSize: folderSizeTools
        case .activity: activityTools
        case .users: userTools(on: host)
        case .trash: trashTools
        case .appearance, .files, .folders, .storage, .serverInfo, .serverTools, .versions, .about: .none
        }
    }

    private var newTokenTools: SettingsHeaderTools {
        guard let tokens = security.apiTokens else { return .none }
        return .newToken(isDisabled: tokens.phase != .loaded || tokens.hasReachedLimit || tokens.isWorking)
    }

    private var serverDetailsTools: SettingsHeaderTools {
        guard let server = admin.serverDetails else { return .none }
        return .save(.init(
            title: L10n.ServerDetails.updateButton,
            isSaving: server.isSaving,
            isEnabled: server.isSaveEnabled,
            tap: .serverSave
        ))
    }

    private var thumbnailTools: SettingsHeaderTools {
        guard let thumbnails = admin.thumbnailSettings, thumbnails.form.showsForm else { return .none }
        return .save(.init(
            title: L10n.ThumbnailSettings.saveButton,
            isSaving: thumbnails.form.isSaving,
            isEnabled: thumbnails.isSaveEnabled,
            tap: .thumbnailsSave
        ))
    }

    private func userTools(on host: SettingsHost) -> SettingsHeaderTools {
        guard let users = admin.userManagement else { return .none }
        switch (host, users.listDisplay) {
        case (.pad, .failed), (.pad, .empty): return .none
        case (.mac, _), (.pad, .loading), (.pad, .noMatches), (.pad, .users): return .createUser
        }
    }

    private func accessRuleTools(on host: SettingsHost) -> SettingsHeaderTools {
        guard let rules = admin.accessRules, rules.showsForm else { return .none }
        if host == .pad {
            return rules.showsEmptyGuide ? .none : .newAccessRule(isDisabled: !rules.canAddRule)
        }
        let save = SettingsHeaderTools.SaveButton(
            title: L10n.AccessRules.saveButton,
            isSaving: rules.isSaving,
            isEnabled: rules.isSaveEnabled,
            tap: .accessRulesSave
        )
        guard !rules.showsEmptyGuide else { return rules.isDirty ? .save(save) : .none }
        return .buttonAndSave(
            .init(title: L10n.AccessRules.addRule, isDisabled: !rules.canAddRule, tap: .addAccessRule),
            save
        )
    }

    private var uploadTools: SettingsHeaderTools {
        guard let uploads = admin.uploadSettings, uploads.form.showsForm else { return .none }
        return .save(.init(
            title: L10n.UploadSettings.saveButton,
            isSaving: uploads.form.isSaving,
            isEnabled: uploads.isSaveEnabled,
            tap: .uploadsSave
        ))
    }

    private var ffmpegTools: SettingsHeaderTools {
        guard let ffmpeg = admin.ffmpegSettings, ffmpeg.form.showsForm else { return .none }
        return .save(.init(
            title: L10n.FfmpegSettings.saveButton,
            isSaving: ffmpeg.form.isSaving,
            isEnabled: ffmpeg.isSaveEnabled,
            tap: .ffmpegSave
        ))
    }

    private var searchIndexTools: SettingsHeaderTools {
        guard let search = admin.searchIndexSettings, search.showsForm else { return .none }
        return .buttonAndSave(
            .init(
                title: L10n.SearchIndexSettings.discardButton,
                isDisabled: !search.isDirty || search.isSaving,
                tap: .searchIndexDiscard
            ),
            .init(
                title: L10n.SearchIndexSettings.saveButton,
                isSaving: search.isSaving,
                isEnabled: search.isSaveEnabled,
                tap: .searchIndexSave
            )
        )
    }

    private var folderSizeTools: SettingsHeaderTools {
        guard let sizes = admin.folderSizeSettings, sizes.showsForm else { return .none }
        return .buttonAndSave(
            .init(
                title: L10n.FolderSizeSettings.discardButton,
                isDisabled: !sizes.isDirty || sizes.isSaving,
                tap: .folderSizeDiscard
            ),
            .init(
                title: L10n.FolderSizeSettings.saveButton,
                isSaving: sizes.isSaving,
                isEnabled: sizes.isSaveEnabled,
                tap: .folderSizeSave
            )
        )
    }

    private var activityTools: SettingsHeaderTools {
        guard let activity = admin.activityLog, !activity.isUnavailable, activity.phase.errorMessage == nil else {
            return .none
        }
        return .save(.init(
            title: L10n.ActivityLog.saveButton,
            isSaving: activity.isSavingSettings,
            isEnabled: activity.isSaveSettingsEnabled,
            tap: .activitySave
        ))
    }

    private var trashTools: SettingsHeaderTools {
        guard let trash = admin.trashSettings, trash.showsForm else { return .none }
        return .buttonAndSave(
            .init(
                title: L10n.TrashSettings.runMaintenance,
                isDisabled: trash.isMaintaining || trash.zones.isEmpty,
                isRunning: trash.isMaintaining,
                tap: .trashMaintenance
            ),
            .init(
                title: L10n.TrashSettings.saveButton,
                isSaving: trash.isSaving,
                isEnabled: trash.isSaveEnabled,
                tap: .trashSave
            )
        )
    }
}

extension StoreOf<SettingsFeature> {
    func send(_ tap: SettingsHeaderTap) {
        if let animation = tap.animation {
            send(tap.action, animation: animation)
        } else {
            send(tap.action)
        }
    }
}
