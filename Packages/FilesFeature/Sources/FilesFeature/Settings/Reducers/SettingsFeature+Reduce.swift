import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature {
    func reduceSettings(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .userManagementButtonTapped:
            state.userManagement = UserManagementFeature.State(
                serverURL: state.serverURL,
                currentUserID: state.user.id
            )
            return .none

        case let .security(.delegate(.requireSignInChanged(accountID, requireSignIn))):
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case .accountSettingsTapped:
            state.categoryPath = [.accounts]
            return .none

        case .account(.delegate(.signOut)):
            return .send(.delegate(.signOutButtonTapped))

        case let .account(.delegate(.switchRequested(id))):
            guard !state.hasUnsavedAdminChanges else {
                state.accountPendingSwitch = id
                return .none
            }
            return .send(.delegate(.switchAccount(id)))

        case let .account(.delegate(.switchAccount(id))):
            return .send(.delegate(.switchAccount(id)))

        case let .account(.delegate(.removeAccount(id))):
            return .send(.delegate(.removeAccount(id)))

        case let .account(.delegate(.addAccountRequested(serverURL))):
            return .send(.delegate(.addAccountRequested(on: serverURL)))

        case let .categoryPathChanged(path):
            state.categoryPath = path
            return .none

        case .security, .account:
            return .none

        default:
            return reduceServerDetailsAndSavedToast(&state, action)
        }
    }

    func reduceServerDetailsAndSavedToast(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .serverDetailsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.serverDetails = ServerDetailsFeature.State(
                serverURL: state.serverURL,
                branding: state.branding
            )
            return .none

        case .thumbnailSettings(.presented(.delegate(.saved))),
             .accessRules(.presented(.delegate(.saved))),
             .uploadSettings(.presented(.delegate(.saved))),
             .ffmpegSettings(.presented(.delegate(.saved))),
             .searchIndexSettings(.presented(.delegate(.saved))),
             .folderSizeSettings(.presented(.delegate(.saved))),
             .activityLog(.presented(.saveSettingsResponse(.success))),
             .trashSettings(.presented(.saveResponse(.success))):
            state.savedToast = L10n.Settings.changesSaved
            return .none

        case .savedToastShown:
            state.savedToast = nil
            return .none

        case .storage(.delegate(.allDownloadsRemoved)):
            return .send(.delegate(.allDownloadsRemoved))

        case .userManagement, .serverDetails, .thumbnailSettings,
             .accessRules, .uploadSettings, .serverTools, .ffmpegSettings, .searchIndexSettings,
             .folderSizeSettings, .activityLog, .trashSettings, .versionedFiles:
            return .none

        case .thumbnailSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .accessRulesButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.accessRules = AccessRulesFeature.State(serverURL: state.serverURL)
            return .none

        default:
            return reduceUploadSettingsAndServerToolsButtonTapped(&state, action)
        }
    }

    func reduceUploadSettingsAndServerToolsButtonTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .uploadSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.uploadSettings = UploadSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .serverToolsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.serverTools = ServerToolsFeature.State(serverURL: state.serverURL)
            return .none

        case .ffmpegSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.ffmpegSettings = FFmpegSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .searchIndexSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .folderSizeSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: state.serverURL)
            return .none

        default:
            return reduceActivityLogAndTrashButtonTapped(&state, action)
        }
    }

    func reduceActivityLogAndTrashButtonTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .activityLogButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.activityLog = ActivityLogFeature.State(serverURL: state.serverURL)
            return .none

        case .trashSettingsButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.trashSettings = TrashSettingsFeature.State(serverURL: state.serverURL)
            return .none

        case .versionedFilesButtonTapped:
            guard state.user.isAdmin else { return .none }
            state.versionedFiles = VersionedFilesFeature.State(serverURL: state.serverURL)
            return .none

        case .macCategorySelected, .categoryLeft, .selectionDiscardConfirmed, .selectionDiscardCancelled,
             .macWindowAppeared, .macWindowDisappeared, .discardPromptRequested, .licensesTapped, .promptDismissed:
            return reduceMacWindow(&state, action)

        default:
            return reduceAdminPaneLeftAndOfflineDelegates(&state, action)
        }
    }
}
