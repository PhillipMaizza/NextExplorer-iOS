import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Foundation
import Localization
import NetworkClient
import ShareUploads

extension SettingsFeature.State {
    var hasUnsavedAdminChanges: Bool {
        SettingsFeature.AdminPane.allCases.contains(where: hasUnsavedChanges(in:))
    }

    func hasUnsavedChanges(in pane: SettingsFeature.AdminPane) -> Bool {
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
        case .users: userManagement?.detail?.isProfileDirty == true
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
