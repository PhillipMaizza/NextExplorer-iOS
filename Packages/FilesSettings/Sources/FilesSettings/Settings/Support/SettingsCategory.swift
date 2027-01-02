import CoreModels
import DesignSystem
import FilesServerSettings
import Localization
import SwiftUI

public enum SettingsCategory: String, CaseIterable, Identifiable, Sendable {
    case accounts
    case appearance
    case files
    case folders
    case storage
    case apiTokens
    case serverInfo
    case branding
    case users
    case thumbnails
    case accessRules
    case uploads
    case searchIndex
    case folderSize
    case ffmpeg
    case activity
    case serverTools
    case trash
    case versions
    case about

    public var id: String {
        rawValue
    }

    var adminPane: AdminSettingsFeature.AdminPane? {
        switch self {
        case .branding: .branding
        case .users: .users
        case .thumbnails: .thumbnails
        case .accessRules: .accessRules
        case .uploads: .uploads
        case .searchIndex: .searchIndex
        case .folderSize: .folderSize
        case .ffmpeg: .ffmpeg
        case .activity: .activity
        case .serverTools: .serverTools
        case .trash: .trash
        case .versions: .versions
        case .accounts, .appearance, .files, .folders, .storage, .apiTokens, .serverInfo, .about: nil
        }
    }

    static let visibleToEveryone: [Self] = [
        .accounts,
        .appearance,
        .files,
        .folders,
        .storage,
        .apiTokens,
        .serverInfo,
    ]

    static let admin: [Self] = [
        .branding,
        .users,
        .thumbnails,
        .accessRules,
        .uploads,
        .searchIndex,
        .folderSize,
        .ffmpeg,
        .trash,
        .versions,
        .activity,
        .serverTools,
    ]
    static let app: [Self] = [.about]

    var serverRequirement: ServerFeatureRequirement? {
        switch self {
        case .trash: .trash
        case .versions: .fileVersions
        case .activity: .activityLog
        case .folderSize: .folderSizes
        case .accounts, .appearance, .files, .folders, .storage, .apiTokens, .serverInfo, .branding, .users,
             .thumbnails, .accessRules, .uploads, .searchIndex, .ffmpeg, .serverTools, .about: nil
        }
    }

    var headerTitle: String? {
        switch self {
        case .about: nil
        case .accounts, .appearance, .files, .folders, .storage, .apiTokens, .serverInfo, .branding, .users,
             .thumbnails,
             .accessRules, .uploads, .searchIndex, .folderSize, .ffmpeg, .activity, .serverTools, .trash,
             .versions: title
        }
    }

    var subtitle: String? {
        switch self {
        case .thumbnails: L10n.ThumbnailSettings.subtitle
        case .accessRules: L10n.AccessRules.subtitle
        case .uploads: L10n.UploadSettings.subtitle
        case .searchIndex: L10n.SearchIndexSettings.purpose
        case .folderSize: L10n.FolderSizeSettings.purpose
        case .ffmpeg: L10n.FfmpegSettings.subtitle
        case .activity: L10n.ActivityLog.subtitle
        case .serverTools: L10n.ServerTools.subtitle
        case .apiTokens: L10n.ApiTokens.intro
        case .accounts, .appearance, .files, .folders, .storage, .serverInfo, .branding, .users, .trash,
             .versions, .about: nil
        }
    }

    var title: String {
        switch self {
        case .accounts: L10n.Settings.sectionAccounts
        case .appearance: L10n.Settings.rowAppearance
        case .files: L10n.Settings.sectionFiles
        case .folders: L10n.Settings.sectionFolders
        case .storage: L10n.Settings.sectionStorage
        case .apiTokens: L10n.ApiTokens.navigationTitle
        case .serverInfo: L10n.Settings.rowServer
        case .branding: L10n.Settings.rowBranding
        case .users: L10n.Settings.rowUserManagement
        case .thumbnails: L10n.Settings.rowThumbnails
        case .accessRules: L10n.Settings.rowAccessRules
        case .uploads: L10n.UploadSettings.navigationTitle
        case .searchIndex: L10n.SearchIndexSettings.navigationTitle
        case .folderSize: L10n.FolderSizeSettings.navigationTitle
        case .ffmpeg: L10n.FfmpegSettings.navigationTitle
        case .activity: L10n.ActivityLog.navigationTitle
        case .serverTools: L10n.ServerTools.navigationTitle
        case .trash: L10n.TrashSettings.navigationTitle
        case .versions: L10n.VersionedFiles.navigationTitle
        case .about: L10n.Settings.sectionInfo
        }
    }

    var icon: Image {
        switch self {
        case .accounts: IconKit.account
        case .appearance: IconKit.paintbrush
        case .files: IconKit.document
        case .folders: IconKit.folder
        case .storage: IconKit.drive
        case .apiTokens: IconKit.key
        case .serverInfo: IconKit.serverRack
        case .branding: IconKit.rename
        case .users: IconKit.people
        case .thumbnails: IconKit.photo
        case .accessRules: IconKit.accessRules
        case .uploads: IconKit.upload
        case .searchIndex: IconKit.search
        case .folderSize: IconKit.folderSize
        case .ffmpeg: IconKit.film
        case .activity: IconKit.time
        case .serverTools: IconKit.gearshape
        case .trash: IconKit.delete
        case .versions: IconKit.versions
        case .about: IconKit.info
        }
    }
}
