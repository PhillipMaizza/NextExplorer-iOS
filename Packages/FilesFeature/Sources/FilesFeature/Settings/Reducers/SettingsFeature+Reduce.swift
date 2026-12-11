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

        case .changePasswordButtonTapped:
            state.changePassword = ChangePasswordFeature.State(
                serverURL: state.serverURL,
                mode: state.passwordStatus == .absent ? .add : .change
            )
            return .none

        case let .authMethodsResponse(.success(methods)):
            state.passwordStatus = methods.hasPassword ? .present : .absent
            return .none

        case .authMethodsResponse(.failure):
            if state.passwordStatus == .unknown {
                state.passwordStatus = .unconfirmed
            }
            return .none

        case let .authStatusResponse(.success(status)):
            state.localSignInStatus = status.isLocalEnabled ? .enabled : .disabled
            return .none

        case .authStatusResponse(.failure):
            if state.localSignInStatus == .unknown {
                state.localSignInStatus = .unconfirmed
            }
            return .none

        case .signInStatusRequested:
            guard !state.isSignInStatusSettled else { return .none }
            return loadSignInStatus(serverURL: state.serverURL)

        default:
            return reduceChangePassword(&state, action)
        }
    }

    func reduceChangePassword(_ state: inout State, _ action: Action) -> Effect<Action> {
        switch action {
        case .changePassword(.presented(.delegate(.passwordAdded))):
            state.passwordStatus = .present
            state.changePassword = nil
            return .none

        case let .requireSignInChanged(requireSignIn):
            let accountID = state.activeAccount.id
            state.$accounts.withLock { accounts in
                guard let index = accounts.firstIndex(where: { $0.id == accountID }) else { return }
                accounts[index].requireSignIn = requireSignIn
            }
            return .send(.delegate(.requireSignInChanged(accountID: accountID, requireSignIn)))

        case .twoFactorButtonTapped:
            state.twoFactor = TwoFactorFeature.State(serverURL: state.serverURL)
            return .none

        case .accountSettingsTapped:
            state.categoryPath = [.accounts]
            return .none

        case let .accountPanelChanged(panel):
            state.accountPanel = panel
            return .none

        case let .categoryPathChanged(path):
            state.categoryPath = path
            return .none

        case .apiTokensButtonTapped:
            state.apiTokens = APITokensFeature.State(
                serverURL: state.serverURL,
                isPasswordRequired: state.passwordStatus != .absent
            )
            return .none

        default:
            return reduceApiTokensAndServerDetailsButtonTapped(&state, action)
        }
    }

    func reduceApiTokensAndServerDetailsButtonTapped(_ state: inout State, _ action: Action) -> Effect<Action> {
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

        case .userManagement, .changePassword, .twoFactor, .apiTokens, .serverDetails, .thumbnailSettings,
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
            return reduceAdminPaneLeftAndOfflineDownloadButtonTapped(&state, action)
        }
    }
}
