import CoreModels
import DependenciesMacros
import Foundation
import NetworkClient

@DependencyClient
public struct FilesClient: Sendable {
    /// `GET /api/browse/*`, revalidated with `If-None-Match` against the cached listing's
    /// `ETag`: a `304` returns the cached copy without re transferring, a `200` replaces it.
    /// Either way the on disk cache is refreshed. Throws `.offline` (etc.) on a transport
    /// failure so the caller can fall back to the cache itself.
    public var browse: @Sendable (_ serverURL: URL, _ path: String) async throws -> BrowseResult
    /// Best effort background refresh of `path` into the offline cache, over the low priority
    /// session, revalidated with `If-None-Match`. Never throws: a failure just leaves the
    /// existing cache entry (if any) untouched. Used for depth 1 prefetch of a folder's
    /// subfolders and for refreshing favorited folders at launch.
    public var prefetchDirectory: @Sendable (_ serverURL: URL, _ path: String) async -> Void
    public var search: @Sendable (
        _ serverURL: URL, _ path: String, _ query: String, _ limit: Int?
    ) async throws -> SearchPage
    public var favorites: @Sendable (_ serverURL: URL) async throws -> [Favorite]
    public var addFavorite: @Sendable (_ serverURL: URL, _ path: String) async throws -> Favorite
    public var removeFavorite: @Sendable (_ serverURL: URL, _ path: String) async throws -> Void
    /// `PATCH /api/favorites/:id` (`backend/src/routes/favorites.js`): updates a favorite's
    /// label, icon and colour. An empty `label`/`color` clears it server side; a blank `icon`
    /// falls back to the server default. Returns the single updated favorite.
    public var updateFavorite: @Sendable (
        _ serverURL: URL, _ id: String, _ label: String?, _ icon: String, _ color: String?
    ) async throws -> Favorite
    /// `PATCH /api/favorites/reorder`: `orderedIDs` must list every favorite exactly once or
    /// the server 400s. Returns the full list in the new order (`position` = index).
    public var reorderFavorites: @Sendable (
        _ serverURL: URL, _ orderedIDs: [String]
    ) async throws -> [Favorite]
    public var volumes: @Sendable (_ serverURL: URL) async throws -> [Volume]
    public var fetchPreferences: @Sendable (_ serverURL: URL) async throws -> UserPreferences
    public var updatePreference: @Sendable (
        _ serverURL: URL, _ key: UserPreferenceKey, _ value: Bool
    ) async throws -> Void
    public var saveFolderSort: @Sendable (
        _ serverURL: URL, _ path: String, _ sort: FolderSort
    ) async throws -> FolderSort?
    /// `GET /api/branding`: the server's app name + logo, unauthenticated.
    public var fetchBranding: @Sendable (_ serverURL: URL) async throws -> Branding
    /// `PATCH /api/settings` with `{ branding: {...} }` (admin only; the server 403s a
    /// non-admin). Returns the branding as the server stored it.
    public var updateBranding: @Sendable (
        _ serverURL: URL, _ appName: String, _ appLogoUrl: String
    ) async throws -> Branding
    /// `POST /api/settings/upload-logo` (admin): one JPEG in a `logo` multipart field,
    /// ≤2 MB. Returns the server-relative URL of the stored logo, to be persisted via
    /// `updateBranding`.
    public var uploadServerLogo: @Sendable (_ serverURL: URL, _ jpegData: Data) async throws -> String
    public var renameItem: @Sendable (
        _ serverURL: URL, _ item: FileItem, _ newName: String
    ) async throws -> FileItem
    /// `POST /api/files/folder` (`backend/src/routes/files/folder.js`): creates a subfolder in
    /// `path`, the parent directory's relative path: the server rejects an empty one ("Cannot
    /// create folders in the root path"). A blank `name` becomes "Untitled Folder" server side
    /// and a name collision is auto suffixed rather than erroring. Returns the created folder.
    public var createFolder: @Sendable (
        _ serverURL: URL, _ path: String, _ name: String
    ) async throws -> FileItem
    /// `POST /api/files/file` (`backend/src/routes/files/file.js`): creates an empty file named
    /// `name` (any extension) in `path`, which must not be the root. The server opens it
    /// exclusively, so it never overwrites: a taken name comes back as "name 2.ext". Needs the
    /// folder's create file permission. Returns the created file.
    public var createFile: @Sendable (
        _ serverURL: URL, _ path: String, _ name: String
    ) async throws -> FileItem
    /// `POST /api/files/delete-impact`: how many share links deleting `items` would break.
    /// A warning source for the delete confirmation; the delete itself is never gated on it.
    public var deleteImpact: @Sendable (_ serverURL: URL, _ items: [FileItem]) async throws -> DeleteImpact
    /// `DELETE /api/files`: to the trash when the server has one, unless `permanent`. The answer
    /// says per item where it went; an item the trash refused stays on disk as `kept`. With `onProgress`
    /// the call goes to the streamed delete route and reports progress (0 to 1) as the server works
    /// through the items; a server without the route (404) gets the plain delete instead.
    public var deleteItems: @Sendable (
        _ serverURL: URL, _ items: [FileItem], _ permanent: Bool, _ onProgress: (@Sendable (Double) -> Void)?
    ) async throws -> DeleteOutcome
    /// `POST /api/files/copy` or `/api/files/move` depending on `operation`. `destination` is
    /// the target directory's relative path; the server rejects an empty one ("Cannot copy or
    /// move items to the root path"). With `onProgress`, reports progress (0 to 1, by bytes).
    public var transferItems: @Sendable (
        _ serverURL: URL, _ items: [FileItem], _ destination: String, _ operation: TransferOperation,
        _ onProgress: (@Sendable (Double) -> Void)?
    ) async throws -> TransferResult
    /// `GET /api/files/recent-destinations`: relative folder paths, most recent first.
    public var recentDestinations: @Sendable (_ serverURL: URL) async throws -> [String]
    /// The folder size batch route: the indexed size of the first 500 folders, keyed by the path asked for.
    /// A 404 while the server has folder sizes off, so gate on `ServerFeatures.folderSizeMode`.
    public var folderSizes: @Sendable (_ serverURL: URL, _ paths: [String]) async throws -> [String: FolderSize]
    /// The folder size refresh route: rescans one folder in the background (202).
    public var refreshFolderSize: @Sendable (_ serverURL: URL, _ path: String) async throws -> FolderSize
    public var fetchMetadata: @Sendable (_ serverURL: URL, _ path: String) async throws -> FileMetadata
    /// `GET /api/usage/<path>` (`backend/src/routes/usage.js`): the folder's recursive size
    /// plus the free/total of the filesystem it's on. A denied path comes back all zeros.
    public var fetchUsage: @Sendable (_ serverURL: URL, _ path: String) async throws -> StorageUsage
    /// `GET /api/capabilities` (admin only): which optional programs the server found.
    public var fetchCapabilities: @Sendable (_ serverURL: URL) async throws -> [ServerCapability]
    /// `GET /api/permissions/<path>` (`backend/src/routes/permissions.js`): the file's raw
    /// `stat` mode plus resolved owner/group. Needs read access to the path.
    public var fetchPermissions: @Sendable (_ serverURL: URL, _ path: String) async throws -> FilePermissions
    /// `POST /api/permissions/chmod`: `mode` is a 3-digit octal string ("755"); `recursive`
    /// applies `chmod -R` when the path is a directory. Guests and non-writers get a 403.
    public var changePermissions: @Sendable (
        _ serverURL: URL, _ path: String, _ mode: String, _ recursive: Bool
    ) async throws -> Void
    /// `POST /api/permissions/chown`: at least one of `owner`/`group`. Usually needs root on
    /// the server, so a 403 "requires root/admin" is the common outcome for a non-root server.
    public var changeOwnership: @Sendable (
        _ serverURL: URL, _ path: String, _ owner: String?, _ group: String?
    ) async throws -> Void
    /// `GET /api/versions?path=` (`backend/src/routes/versions.js`): the file's saved versions,
    /// newest first, and the caller's rights over them. Older servers have no such route.
    public var fetchVersions: @Sendable (_ serverURL: URL, _ path: String) async throws -> FileVersionHistory
    /// `POST /api/versions/:id/restore` with `{ path }`: puts the file back as that version had
    /// it; what it held becomes a version itself.
    public var restoreVersion: @Sendable (_ serverURL: URL, _ path: String, _ versionID: String) async throws -> Void
    /// `GET /api/versions/:id/text?path=`: a text version's content, to read before restoring it.
    public var versionText: @Sendable (_ serverURL: URL, _ path: String, _ versionID: String) async throws
        -> FileVersionText
    /// `GET /api/versions/:id/content?path=`, saved to `destination`.
    public var downloadVersion: @Sendable (
        _ serverURL: URL,
        _ path: String,
        _ versionID: String,
        _ destination: URL
    ) async throws -> Void
    /// `POST /api/versions/:id/copy`: a new file in the `destination` folder; returns its path.
    public var copyVersion: @Sendable (
        _ serverURL: URL,
        _ path: String,
        _ versionID: String,
        _ destination: String
    ) async throws -> String
    /// `POST /api/versions/:id/replace`: the version's content goes into the existing file at
    /// `target`, and what that file held becomes a version of it. The versioned file is untouched.
    public var replaceWithVersion: @Sendable (
        _ serverURL: URL, _ path: String, _ versionID: String, _ target: String
    ) async throws -> Void
    /// `PATCH /api/versions/:id`: a nil `label` or `pinned` is left as it is; `""` clears the label.
    public var updateVersion: @Sendable (
        _ serverURL: URL, _ path: String, _ versionID: String, _ label: String?, _ pinned: Bool?
    ) async throws -> FileVersion
    /// `POST /api/versions/delete`: the given versions, or every one when `all`. The file stays.
    public var deleteVersions: @Sendable (_ serverURL: URL, _ path: String, _ ids: [String], _ all: Bool) async throws
        -> Void
    public var thumbnailURL: @Sendable (_ serverURL: URL, _ path: String) async throws -> URL?
    public var previewFile: @Sendable (_ serverURL: URL, _ item: FileItem) async throws -> URL
    /// `previewFile` served over a low priority session with a capped connection pool, for
    /// opportunistic fetches (PDF first page thumbnails while browsing) that must not compete
    /// with interactive traffic. Same cache slot as `previewFile`: a hit returns with no
    /// network, and a later tap-to-open reuses whatever this downloaded.
    public var previewFileLowPriority: @Sendable (_ serverURL: URL, _ item: FileItem) async throws -> URL
    public var fetchTextContent: @Sendable (_ serverURL: URL, _ path: String) async throws -> String
    public var saveTextContent: @Sendable (_ serverURL: URL, _ path: String, _ content: String) async throws -> Void
    public var openOfficeDocument: @Sendable (
        _ serverURL: URL,
        _ path: String,
        _ mode: OfficeEditorMode,
        _ theme: OfficeEditorTheme
    ) async throws -> OfficeLaunch
    public var heartbeatOfficeSession: @Sendable (_ serverURL: URL, _ path: String, _ sessionID: String) async throws
        -> Void
    public var forceSaveOfficeDocument: @Sendable (
        _ serverURL: URL,
        _ path: String,
        _ sessionID: String,
        _ reason: OfficeSaveReason
    ) async throws -> Void
    public var endOfficeSession: @Sendable (_ serverURL: URL, _ path: String, _ sessionID: String) async throws -> Void
    public var extractZip: @Sendable (_ serverURL: URL, _ item: FileItem, _ password: String?) async throws -> FileItem
    public var extractZipHere: @Sendable (_ serverURL: URL, _ item: FileItem, _ password: String?) async throws
        -> [FileItem]
    public var listArchive: @Sendable (
        _ serverURL: URL, _ archive: FileItem, _ inside: String
    ) async throws -> ArchiveListing
    public var downloadArchiveEntry: @Sendable (
        _ serverURL: URL, _ archive: FileItem, _ entryPath: String
    ) async throws -> URL
    public var extractArchiveEntries: @Sendable (
        _ serverURL: URL, _ archive: FileItem, _ entryPaths: [String]
    ) async throws -> [FileItem]
    public var downloadRawFile: @Sendable (_ serverURL: URL, _ item: FileItem) async throws -> URL
    /// `downloadRawFile` over the low priority session, for document thumbnails while browsing. Same
    /// cache slot, so a later tap to open reuses whatever this downloaded.
    public var downloadRawFileLowPriority: @Sendable (_ serverURL: URL, _ item: FileItem) async throws -> URL
    /// Streams `item`'s verbatim bytes into the durable offline store (`OfflineFileStore`), so it
    /// later opens with no network. Returns the local file; a file already pinned returns
    /// immediately. Used by the offline download engine to walk a pinned folder file by file.
    /// `onProgress` reports this file's fractional transfer (0...1), already throttled in the network
    /// layer; a cache hit returns at once without reporting.
    public var offlineDownloadFile: @Sendable (
        _ serverURL: URL,
        _ item: FileItem,
        _ onProgress: @Sendable @escaping (_ fraction: Double) -> Void
    ) async throws -> URL
    /// `POST /api/download` for the Downloads queue: a file streams back verbatim, a folder as a
    /// zip the server builds on the fly (no archive left on the server). Returns a temporary file
    /// the caller owns and must move or delete. `onProgress` reports bytes received, with the total
    /// when the server sends one (a streamed folder zip has none).
    public var downloadItem: @Sendable (
        _ serverURL: URL,
        _ item: FileItem,
        _ onProgress: @Sendable @escaping (_ progress: TransferProgress) -> Void
    ) async throws -> URL
    public var downloadArchive: @Sendable (
        _ serverURL: URL,
        _ items: [FileItem],
        _ basePath: String,
        _ onProgress: @Sendable @escaping (_ progress: TransferProgress) -> Void
    ) async throws -> URL
    public var flushDownloadConnections: @Sendable () async -> Void
    public var uploadFile: @Sendable (
        _ serverURL: URL,
        _ fileURL: URL,
        _ fileName: String,
        _ destination: String,
        _ onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> Void
    public var reserveFolderUpload: @Sendable (
        _ serverURL: URL, _ destination: String, _ folderName: String
    ) async throws -> String
    public var compressItems: @Sendable (_ serverURL: URL, _ items: [FileItem]) async throws -> FileItem
    public var createShareLink: @Sendable (
        _ serverURL: URL, _ request: CreateShareLinkRequest
    ) async throws -> CreatedShare
    public var mySharedLinks: @Sendable (_ serverURL: URL) async throws -> [Share]
    public var sharedWithMeLinks: @Sendable (_ serverURL: URL) async throws -> [Share]
    /// `PUT /api/shares/:id` (owner only): applies the fields in `request` and returns the
    /// updated share.
    public var updateShareLink: @Sendable (
        _ serverURL: URL, _ shareID: String, _ request: UpdateShareRequest
    ) async throws -> Share
    public var deleteShareLink: @Sendable (_ serverURL: URL, _ shareID: String) async throws -> Void
    /// `GET /api/users/shareable`: every user except the caller, for a user specific share.
    public var shareableUsers: @Sendable (_ serverURL: URL) async throws -> [User]
    /// `GET /api/share/<token>/info`: public metadata for a share link a recipient was sent.
    /// Unauthenticated; a bad token 404s.
    public var resolveShareLink: @Sendable (_ serverURL: URL, _ token: String) async throws -> ShareInfo

    /// `POST /api/auth/password`: the signed in user changes their own local password. Needs
    /// the current password; rate limited server side.
    public var changeOwnPassword: @Sendable (
        _ serverURL: URL, _ currentPassword: String, _ newPassword: String
    ) async throws -> Void

    /// `POST /api/auth/password/add`: an account that signs in through single sign on adds a
    /// password, so it can also use the sign in form.
    public var addOwnPassword: @Sendable (_ serverURL: URL, _ password: String) async throws -> Void

    /// `GET /api/auth/methods`: how the signed in account can sign in.
    public var fetchAuthMethods: @Sendable (_ serverURL: URL) async throws -> [SignInMethod]

    /// `GET /api/auth/status`: whether the server lets accounts sign in with a password. Off on an
    /// `AUTH_MODE=oidc` server, where a password or a second factor on the account does nothing.
    public var fetchAuthStatus: @Sendable (_ serverURL: URL) async throws -> AuthStatus

    /// `GET /api/auth/totp`: whether the account asks for a code at sign in.
    public var fetchTwoFactorStatus: @Sendable (_ serverURL: URL) async throws -> TwoFactorStatus
    /// `POST /api/auth/totp/start`: draws the secret to put in an authenticator app. Turns nothing on.
    public var beginTwoFactorSetup: @Sendable (_ serverURL: URL) async throws -> TwoFactorSetup
    /// `POST /api/auth/totp/confirm`: turns it on with a code from the app; answers the recovery codes.
    public var confirmTwoFactorSetup: @Sendable (_ serverURL: URL, _ code: String) async throws -> [String]
    public var replaceRecoveryCodes: @Sendable (_ serverURL: URL, _ password: String) async throws -> [String]
    /// `DELETE /api/auth/totp`: turns it off, with the password.
    public var disableTwoFactor: @Sendable (_ serverURL: URL, _ password: String) async throws -> Void
    /// `GET /api/auth/tokens`: the account's API tokens, never their secrets.
    public var fetchAPITokens: @Sendable (_ serverURL: URL) async throws -> [APIToken]
    /// `POST /api/auth/tokens`: makes one. `password` is sent only when the account has one.
    /// The secret in the reply is shown once.
    public var createAPIToken: @Sendable (
        _ serverURL: URL,
        _ name: String,
        _ scope: APIToken.Scope,
        _ expiresInDays: Int?,
        _ password: String?
    ) async throws -> IssuedAPIToken
    /// `PATCH /api/auth/tokens/:id`: a new name, so two tokens can be told apart.
    public var renameAPIToken: @Sendable (_ serverURL: URL, _ id: String, _ name: String) async throws -> APIToken
    /// `DELETE /api/auth/tokens/:id`: no password, revoking is the safe direction.
    public var revokeAPIToken: @Sendable (_ serverURL: URL, _ id: String) async throws -> Void

    // MARK: Admin user management (all require the caller to have the `admin` role)

    /// `GET /api/features`: the server's feature flags (currently just user volumes).
    public var serverFeatures: @Sendable (_ serverURL: URL) async throws -> ServerFeatures

    /// `GET /api/settings`: the admin-only `thumbnails` + `access.rules` slice. Both are
    /// absent for non-admins (nil / empty).
    public var fetchSystemSettings: @Sendable (_ serverURL: URL) async throws -> SystemSettings
    /// `PATCH /api/settings` with `{ thumbnails: {...} }` (admin only). Returns the merged
    /// thumbnail settings from the echo. A non-admin caller gets a 403 message.
    public var updateThumbnailSettings: @Sendable (
        _ serverURL: URL, _ settings: ThumbnailSettings
    ) async throws -> ThumbnailSettings
    /// `GET /api/activity` (admin only): a page of the log, narrowed by the filter and continuing
    /// from `before`, the previous page's `nextBefore`.
    public var fetchActivity: @Sendable (
        _ serverURL: URL, _ filter: ActivityFilter, _ before: String?
    ) async throws -> ActivityPage
    /// `DELETE /api/activity` (admin only): empties the log.
    public var clearActivity: @Sendable (_ serverURL: URL) async throws -> Void
    /// `GET /api/versions/admin/files` (admin only): a page of every file that has a history.
    public var fetchVersionedFiles: @Sendable (
        _ serverURL: URL, _ filter: VersionedFilesFilter, _ offset: Int, _ limit: Int
    ) async throws -> VersionedFilesPage
    /// `GET /api/versions/admin/files/:id` (admin only): one history and its versions.
    public var fetchVersionedFile: @Sendable (_ serverURL: URL, _ id: String) async throws -> VersionedFileDetail
    /// `POST /api/versions/admin/files/:id/delete` (admin only): the named versions, or every one
    /// when `ids` is nil.
    public var deleteVersionsOfFile: @Sendable (
        _ serverURL: URL, _ id: String, _ ids: [String]?
    ) async throws -> VersionsDeletion
    /// `GET /api/trash/zones` (admin only): each volume's trash and versions space.
    public var fetchTrashZones: @Sendable (_ serverURL: URL) async throws -> [TrashZone]
    /// `POST /api/trash/verify` (admin only): checks every volume against its invariants.
    public var verifyTrash: @Sendable (_ serverURL: URL) async throws -> [TrashVerification]
    /// `POST /api/trash/maintenance` (admin only): runs the maintenance pass now.
    public var runTrashMaintenance: @Sendable (_ serverURL: URL) async throws -> Void
    /// `GET /api/trash`: the person's trash, newest first. Never cached.
    public var fetchTrash: @Sendable (_ serverURL: URL) async throws -> TrashListing
    /// `GET /api/trash/items/:id/entries`: a deleted folder's content at `path` inside it ("" for its top).
    public var fetchTrashEntries: @Sendable (
        _ serverURL: URL, _ itemID: String, _ path: String
    ) async throws -> TrashFolderListing
    /// `GET /api/trash/items/:id/text`: a text file in the trash, the item itself (`path` "") or an entry.
    public var fetchTrashText: @Sendable (_ serverURL: URL, _ itemID: String, _ path: String) async throws -> TrashText
    /// Restores where each came from, or into the `destination` folder when set. `shares` is always sent:
    /// the server drops the share links when it is missing. A restore into a folder copies and reports
    /// how far it is (0 to 1) through `onProgress` as it goes.
    public var restoreTrash: @Sendable (
        _ serverURL: URL,
        _ target: TrashTarget,
        _ destination: String?,
        _ shares: ShareLinkChoice,
        _ onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> TrashActionResult
    /// `POST /api/trash/delete`: removes items for good; `forgetUnavailable` (administrators only)
    /// drops the record of an item whose volume is gone.
    public var purgeTrash: @Sendable (
        _ serverURL: URL, _ ids: [String], _ forgetUnavailable: Bool
    ) async throws -> TrashActionResult
    /// `POST /api/trash/empty`: everything the person can see in the trash, for good.
    public var emptyTrash: @Sendable (_ serverURL: URL) async throws -> TrashEmptySummary
    /// `PATCH /api/settings` with only the sections set on the patch (admin only). The server merges
    /// each one and echoes the settings back, which is returned so the caller keeps what it saved.
    public var updateSystemSettings: @Sendable (
        _ serverURL: URL, _ patch: SystemSettingsPatch
    ) async throws -> SystemSettings
    /// `PATCH /api/settings` with `{ access: { rules: [...] } }` (admin only). The array
    /// replaces the stored rules wholesale; the echo carries the server-normalised result.
    public var updateAccessRules: @Sendable (
        _ serverURL: URL, _ rules: [AccessRule]
    ) async throws -> [AccessRule]
    /// `GET /api/users`: every user with roles and auth methods.
    public var listUsers: @Sendable (_ serverURL: URL) async throws -> [User]
    /// `POST /api/users`: create a user with a local password.
    public var createUser: @Sendable (_ serverURL: URL, _ request: CreateUserRequest) async throws -> User
    /// `PATCH /api/users/:id`: update profile fields and roles.
    public var updateUser: @Sendable (
        _ serverURL: URL, _ userID: String, _ request: UpdateUserRequest
    ) async throws -> User
    /// `POST /api/users/:id/password`: set a user's local password (no current password needed).
    public var setUserPassword: @Sendable (
        _ serverURL: URL, _ userID: String, _ newPassword: String
    ) async throws -> Void
    /// `DELETE /api/users/:id`: remove a user. The server rejects deleting yourself or the last admin.
    public var deleteUser: @Sendable (_ serverURL: URL, _ userID: String) async throws -> Void
    public var resetUserSecurity: @Sendable (
        _ serverURL: URL, _ userID: String, _ reset: UserSecurityReset
    ) async throws -> Void

    // MARK: Admin per user volumes (also require the `USER_VOLUMES` feature)

    public var userVolumes: @Sendable (_ serverURL: URL, _ userID: String) async throws -> [UserVolume]
    /// `POST /api/users/:id/volumes`.
    public var addUserVolume: @Sendable (
        _ serverURL: URL, _ userID: String, _ request: AddUserVolumeRequest
    ) async throws -> UserVolume
    /// `PATCH /api/users/:id/volumes/:volumeID`: label and access mode.
    public var updateUserVolume: @Sendable (
        _ serverURL: URL, _ userID: String, _ volumeID: String, _ label: String?, _ accessMode: ShareAccessMode
    ) async throws -> UserVolume
    /// `DELETE /api/users/:id/volumes/:volumeID`.
    public var removeUserVolume: @Sendable (
        _ serverURL: URL, _ userID: String, _ volumeID: String
    ) async throws -> Void
    /// `GET /api/admin/browse-directories?path=`: directory picker for assigning a volume.
    public var browseAdminDirectories: @Sendable (
        _ serverURL: URL, _ path: String?
    ) async throws -> AdminDirectoryListing
}

public extension FilesClient {
    /// The same `GET /api/preview?path=...` URL `previewFile` downloads, exposed as a plain
    /// synchronous URL for streamable media (video/audio): `AVPlayer` can play it directly,
    /// using the server's existing HTTP Range support for seeking, without buffering the
    /// whole file into memory first the way a full download would.
    static func previewURL(serverURL: URL, item: FileItem) -> URL? {
        try? FilesService.url(serverURL: serverURL, path: APIPath.preview, items: [(QueryKey.path, item.id)])
    }

    /// `GET /api/raw?path=...`: the file served verbatim (`text/plain`, `nosniff`). Handed to
    /// Safari for "Open in Browser": the server has no rendered-HTML endpoint, and cookie auth
    /// means Safari may hit a login page first (or 401 if the server requires auth).
    static func rawFileURL(serverURL: URL, item: FileItem) -> URL? {
        try? FilesService.url(serverURL: serverURL, path: APIPath.raw, items: [(QueryKey.path, item.id)])
    }
}

public extension FilesClient {
    /// The shortest term the app searches. The server's own floor is 3 (`MIN_TERM_LENGTH` in
    /// backend `routes/search.js`); a two character term goes out as `SearchTerm.serverQuery`.
    static let minimumSearchTermLength = 2
    /// How far Show more widens a search, as the web client steps it (`LIMIT_STEPS` in
    /// `SearchResultsView.vue`); the last step is the backend's own `MAX_LIMIT`.
    static let searchLimitSteps = [100, 300, 500]
    /// How long typing waits before a search is sent, as the web client waits
    /// (`useDebounceFn(runSearch, 350)` in `SpotlightSearch.vue`): short enough to feel
    /// immediate, long enough that typing a word is still one request. A tap (scope, retry,
    /// Show more) is a decision already made and never waits.
    static let searchDebounce: Duration = .milliseconds(350)
}
