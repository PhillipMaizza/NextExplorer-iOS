import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FolderPickerFeature
import Foundation
import Localization
import NetworkClient
import ShareUploads

public extension SettingsFeature.State {
    internal var hasUnsavedAdminChanges: Bool {
        SettingsFeature.AdminPane.allCases.contains(where: hasUnsavedChanges(in:))
    }

    internal func hasUnsavedChanges(in pane: SettingsFeature.AdminPane) -> Bool {
        switch pane {
        case .server: serverDetails?.isDirty == true
        case .thumbnails: thumbnailSettings?.isDirty == true
        case .accessRules: accessRules?.isDirty == true
        case .uploads: uploadSettings?.isDirty == true
        case .searchIndex: searchIndexSettings?.isDirty == true
        case .folderSize: folderSizeSettings?.isDirty == true
        case .ffmpeg: ffmpegSettings?.isDirty == true
        case .activity: activityLog?.isSettingsDirty == true
        case .trash: trashSettings?.isDirty == true
        case .users: userManagement?.isProfileDirty == true
        case .versions, .serverTools: false
        }
    }

    internal var accountID: String {
        Self.accountID(serverURL: serverURL, username: user.username)
    }

    internal static func accountID(serverURL: URL, username: String) -> String {
        serverURL.absoluteString + "|" + username
    }

    var isSigningOut: Bool {
        accountChange == .signingOut || accountChange == .leaving
    }

    var isConfirmingSignOut: Bool {
        [.confirmingSignOut, .signingOut, .signOutFailed].contains(accountChange)
    }

    var hasAccountChangeFailed: Bool {
        accountChange == .failed || accountChange == .signOutFailed
    }

    mutating func accountChangeFailed() {
        accountChange = accountChange == .signingOut ? .signOutFailed : .failed
    }

    mutating func clearAccountChangeFailure() {
        switch accountChange {
        case .failed: accountChange = .idle
        case .signOutFailed: accountChange = .confirmingSignOut
        case .idle, .confirmingSignOut, .signingOut, .leaving: break
        }
    }

    var shouldShowPasswordRow: Bool {
        localSignInStatus == .enabled || localSignInStatus == .unconfirmed
    }

    var shouldShowTwoFactorRow: Bool {
        shouldShowPasswordRow && (passwordStatus == .present || passwordStatus == .unconfirmed)
    }

    internal var isSignInStatusSettled: Bool {
        [.present, .absent].contains(passwordStatus) && [.enabled, .disabled].contains(localSignInStatus)
    }
}

extension SettingsFeature.State {
    var clientCertificateDetail: String {
        @Dependency(\.date.now) var now
        return clientCertificateStatus.settingsDetail(now: now)
    }
}
