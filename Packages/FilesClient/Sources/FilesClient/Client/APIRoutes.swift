import Foundation

/// Every server route this client talks to, relative to the server base URL. Kept in one
/// place so a path typo is a compile error, not a 404 at runtime, and so the backend
/// contract is auditable from a single file.
enum APIPath {
    static let browse = "api/browse"
    static let search = "api/search"
    static let favorites = "api/favorites"
    static let favoritesReorder = "api/favorites/reorder"
    static let volumes = "api/volumes"
    static let settings = "api/settings"
    static let activity = "api/activity"
    static let versionsAdminFiles = "api/versions/admin/files"
    static let trashZones = "api/trash/zones"
    static let trashVerify = "api/trash/verify"
    static let trashMaintenance = "api/trash/maintenance"
    static let trash = "api/trash"
    static let trashItems = "api/trash/items"
    static let trashRestore = "api/trash/restore"
    static let trashRestoreTo = "api/trash/restore-to"
    static let trashDelete = "api/trash/delete"
    static let trashEmpty = "api/trash/empty"
    static let branding = "api/branding"
    static let uploadLogo = "api/settings/upload-logo"
    static let features = "api/features"
    static let onlyOfficeConfig = "api/onlyoffice/config"
    static let onlyOfficeHeartbeat = "api/onlyoffice/session-heartbeat"
    static let onlyOfficeForceSave = "api/onlyoffice/force-save"
    static let onlyOfficeSessionEnd = "api/onlyoffice/session-end"
    static let metadata = "api/metadata"
    static let usage = "api/usage"
    static let folderSize = "api/folder-size"
    static let permissions = "api/permissions"
    static let permissionsChmod = "api/permissions/chmod"
    static let permissionsChown = "api/permissions/chown"
    static let versions = "api/versions"
    static let thumbnails = "api/thumbnails"
    static let preview = "api/preview"
    static let raw = "api/raw"
    static let download = "api/download"
    static let upload = "api/upload"
    static let tusUpload = "api/upload/tus"
    static let uploadFolderSession = "api/upload/folder-session"
    static let capabilities = "api/capabilities"
    static let editor = "api/editor"
    static let changeOwnPassword = "api/auth/password"
    static let addOwnPassword = "api/auth/password/add"
    static let authMethods = "api/auth/methods"
    static let authStatus = "api/auth/status"
    static let twoFactor = "api/auth/totp"
    static let twoFactorStart = "api/auth/totp/start"
    static let twoFactorConfirm = "api/auth/totp/confirm"
    static let twoFactorRecoveryCodes = "api/auth/totp/recovery-codes"
    static let apiTokens = "api/auth/tokens"

    static let shares = "api/shares"
    static let sharesSharedWithMe = "api/shares/shared-with-me"
    /// Guest facing share routes (`backend/src/routes/shares.js`, also mounted at `/api/share`).
    static let share = "api/share"
    static let shareInfoComponent = "info"

    static let users = "api/users"
    static let usersShareable = "api/users/shareable"
    static let adminBrowseDirectories = "api/admin/browse-directories"

    static let filesRename = "api/files/rename"
    static let filesFolder = "api/files/folder"
    static let filesFile = "api/files/file"
    static let filesDeleteImpact = "api/files/delete-impact"
    static let files = "api/files"
    static let filesDeleteStream = "api/files/delete-stream"
    static let filesCopy = "api/files/copy"
    static let filesMove = "api/files/move"
    static let filesRecentDestinations = "api/files/recent-destinations"
    static let zipExtract = "api/files/zip/extract"
    static let zipCompress = "api/files/zip/compress"
    static let archiveList = "api/archive/list"
    static let archiveEntry = "api/archive/entry"
    static let archiveExtract = "api/archive/extract"

    /// Trailing components appended to a parent route (`api/users/:id/<component>`).
    enum Component {
        static let password = "password"
        static let volumes = "volumes"
        static let entries = "entries"
        static let batch = "batch"
        static let refresh = "refresh"
        static let text = "text"
        static let restore = "restore"
        static let restoreTo = "restore-to"
    }
}

/// URL query item names.
enum QueryKey {
    static let query = "q"
    static let path = "path"
    static let limit = "limit"
    static let inside = "inside"
    static let entry = "entry"
}

/// `multipart/form-data` field names.
enum MultipartField {
    static let uploadDestination = "uploadTo"
    static let relativePath = "relativePath"
    static let fileData = "filedata"
    static let logo = "logo"
}

/// Keys read out of a raw JSON error body (`{ "error": { "message": "..." } }` or
/// `{ "message": "..." }`).
enum ErrorBodyKey {
    static let error = "error"
    static let message = "message"
}
