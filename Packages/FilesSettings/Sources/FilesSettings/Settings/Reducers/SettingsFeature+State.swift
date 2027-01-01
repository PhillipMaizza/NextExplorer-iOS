import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesServerSettings
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature.State {
    var hasUnsavedAdminChanges: Bool {
        AdminSettingsFeature.AdminPane.allCases.contains(where: hasUnsavedChanges(in:))
    }

    func hasUnsavedChanges(in pane: AdminSettingsFeature.AdminPane) -> Bool {
        switch pane {
        case .branding: admin.serverDetails?.isDirty == true
        case .thumbnails: admin.thumbnailSettings?.isDirty == true
        case .accessRules: admin.accessRules?.isDirty == true
        case .uploads: admin.uploadSettings?.isDirty == true
        case .searchIndex: admin.searchIndexSettings?.isDirty == true
        case .folderSize: admin.folderSizeSettings?.isDirty == true
        case .ffmpeg: admin.ffmpegSettings?.isDirty == true
        case .activity: admin.activityLog?.isSettingsDirty == true
        case .trash: admin.trashSettings?.isDirty == true
        case .users: admin.userManagement?.detail?.isProfileDirty == true
        case .versions, .serverTools: false
        }
    }

    var accountID: String {
        Self.accountID(serverURL: serverURL, username: user.username)
    }

    static func accountID(serverURL: URL, username: String) -> String {
        serverURL.absoluteString + "|" + username
    }
}
