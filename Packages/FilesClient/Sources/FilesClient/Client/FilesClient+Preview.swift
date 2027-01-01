import CoreModels
import Foundation
import NetworkClient
import SampleData

public extension FilesClient {
    static let previewValue = FilesClient(
        browse: { _, path in
            BrowseResult(
                items: FileItem.previewItems,
                access: FileAccess(
                    canRead: true,
                    canWrite: true,
                    canUpload: true,
                    canDelete: true,
                    canShare: true,
                    canDownload: true
                ),
                path: path
            )
        },
        prefetchDirectory: { _, _ in },
        search: { _, _, _, _ in [] },
        favorites: { _ in Favorite.previewFavorites },
        addFavorite: { _, path in
            Favorite(
                id: UUID().uuidString,
                path: path,
                label: nil,
                icon: "star",
                color: nil,
                position: 0,
                createdAt: Date(),
                updatedAt: Date()
            )
        },
        removeFavorite: { _, _ in },
        updateFavorite: { _, id, label, icon, color in
            Favorite(
                id: id,
                path: SampleName.documents,
                label: label,
                icon: icon,
                color: color,
                position: 0,
                createdAt: Date(),
                updatedAt: Date()
            )
        },
        reorderFavorites: { _, orderedIDs in
            orderedIDs.enumerated().map { index, id in
                Favorite(
                    id: id,
                    path: id,
                    label: id,
                    icon: "StarIcon",
                    color: nil,
                    position: index,
                    createdAt: Date(),
                    updatedAt: Date()
                )
            }
        },
        volumes: { _ in Volume.previewVolumes },
        fetchPreferences: { _ in UserPreferences() },
        updatePreference: { _, _, _ in },
        saveFolderSort: { _, _, sort in sort },
        fetchBranding: { _ in
            Branding(appName: SampleName.rivendellCloud, appLogoUrl: "/static/logos/custom-logo.png")
        },
        updateBranding: { _, appName, appLogoUrl in Branding(appName: appName, appLogoUrl: appLogoUrl) },
        uploadServerLogo: { _, _ in "/static/logos/custom-logo.png" },
        renameItem: { _, item, newName in
            item.changing(name: newName)
        },
        createFolder: { _, path, name in
            FileItem(
                name: name.isEmpty ? "Untitled Folder" : name,
                path: path,
                dateModified: Date(),
                size: 0,
                kind: FileItem.directoryKind
            )
        },
        createFile: { _, path, name in
            FileItem(
                name: name.isEmpty ? "Untitled.txt" : name,
                path: path,
                dateModified: Date(),
                size: 0,
                kind: (name as NSString).pathExtension.lowercased()
            )
        },
        deleteImpact: { _, _ in DeleteImpact(shareCount: 0) },
        deleteItems: { _, _, _, _ in DeleteOutcome() },
        transferItems: { _, items, destination, _, _ in previewTransfer(items, destination) },
        recentDestinations: { _ in ["Documents/Projects", "Media/Photos"] },
        folderSizes: { _, paths in
            Dictionary(uniqueKeysWithValues: paths.map { ($0, FolderSize(sizeBytes: 48_000_000, isIndexed: true)) })
        },
        refreshFolderSize: { _, _ in FolderSize(sizeBytes: 48_000_000, isIndexed: true) },
        fetchMetadata: { _, path in
            FileMetadata(
                path: path,
                name: (path as NSString).lastPathComponent,
                kind: FileItem.directoryKind,
                size: 4_096,
                dateModified: Date(),
                dateCreated: Date(),
                directory: FileMetadata.DirectorySummary(
                    totalSize: 10_485_760,
                    fileCount: 42,
                    dirCount: 3,
                    isTruncated: false
                )
            )
        },
        fetchUsage: { _, path in
            path == "home"
                ? StorageUsage(path: path, size: 188_000_000_000, free: 12_000_000_000, total: 200_000_000_000)
                : StorageUsage(path: path, size: 42_000_000_000, free: 58_000_000_000, total: 100_000_000_000)
        },
        fetchCapabilities: { _ in ServerCapability.previewList },
        fetchPermissions: { _, path in
            FilePermissions(
                path: path,
                mode: 0o100_644,
                owner: "phillip",
                group: "staff",
                uid: 501,
                gid: 20,
                isDirectory: false
            )
        },
        changePermissions: { _, _, _, _ in },
        changeOwnership: { _, _, _, _ in },
        fetchVersions: { _, _ in FileVersionHistory.previewHistory },
        restoreVersion: { _, _, _ in },
        versionText: { _, _, _ in
            FileVersionText(name: SampleName.notesText, size: 12, modifiedAt: Date(), content: "Hello, world")
        },
        downloadVersion: { _, _, _, _ in },
        copyVersion: { _, path, _, _ in path },
        replaceWithVersion: { _, _, _, _ in },
        updateVersion: { _, _, versionID, label, pinned in
            FileVersion(
                id: versionID,
                size: 0,
                modifiedAt: Date(),
                capturedAt: Date(),
                label: label,
                isPinned: pinned ?? false
            )
        },
        deleteVersions: { _, _, _, _ in },
        thumbnailURL: { _, _ in nil },
        previewFile: { _, item in
            emptyStandIn(named: item.name, in: "Previews-Preview")
        },
        previewFileLowPriority: { _, item in
            emptyStandIn(named: item.name, in: "Previews-Preview")
        },
        fetchTextContent: { _, _ in "" },
        saveTextContent: { _, _, _ in },
        openOfficeDocument: { _, _, _, _ in throw FilesClientError.offline },
        heartbeatOfficeSession: { _, _, _ in },
        forceSaveOfficeDocument: { _, _, _, _ in },
        endOfficeSession: { _, _, _ in },
        extractZip: { _, item, _ in
            FileItem(
                name: item.name.replacingOccurrences(of: ".zip", with: ""),
                path: item.path,
                dateModified: Date(),
                size: 0,
                kind: FileItem.directoryKind
            )
        },
        extractZipHere: { _, _, _ in [] },
        listArchive: { _, _, inside in
            ArchiveListing(inside: inside, entries: [])
        },
        downloadArchiveEntry: { _, _, entryPath in
            emptyStandIn(named: (entryPath as NSString).lastPathComponent, in: "Downloads-Preview")
        },
        extractArchiveEntries: { _, _, _ in [] },
        downloadRawFile: { _, item in
            emptyStandIn(named: item.name, in: "Downloads-Preview")
        },
        downloadRawFileLowPriority: { _, item in
            emptyStandIn(named: item.name, in: "Downloads-Preview")
        },
        offlineDownloadFile: { _, item, onProgress in
            let fileURL = emptyStandIn(named: item.name, in: "Offline-Preview")
            onProgress(1)
            return fileURL
        },
        downloadItem: { _, _, onProgress in
            let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try? Data().write(to: fileURL)
            onProgress(TransferProgress(receivedBytes: 1, expectedBytes: 1))
            return fileURL
        },
        downloadArchive: { _, _, _, onProgress in
            let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try? Data().write(to: fileURL)
            onProgress(TransferProgress(receivedBytes: 1, expectedBytes: nil))
            return fileURL
        },
        flushDownloadConnections: {},
        uploadFile: { _, _, _, _, onProgress in onProgress(1) },
        reserveFolderUpload: { _, _, folderName in folderName },
        compressItems: { _, items in
            FileItem(name: "\(items[0].name).zip", path: items[0].path, dateModified: Date(), size: 0, kind: "zip")
        },
        createShareLink: { _, request in
            let token = "PREVIEW1234"
            let share = Share(
                id: UUID().uuidString,
                shareToken: token,
                ownerId: "preview-user",
                sourcePath: request.sourcePath,
                isDirectory: false,
                accessMode: request.accessMode,
                sharingType: request.target,
                hasPassword: request.password?.isEmpty == false,
                permissions: request.permissions ?? SharePermissions(),
                expiresAt: request.expiresAt,
                label: request.label,
                createdAt: Date(),
                updatedAt: Date()
            )
            return CreatedShare(
                share: share,
                shareUrl: URL(string: "https://cloud.example.com/share/\(token)")!,
                directFileUrl: URL(string: "https://cloud.example.com/api/share/\(token)/file")!
            )
        },
        mySharedLinks: { _ in Share.previewSharedByMe },
        sharedWithMeLinks: { _ in Share.previewSharedWithMe },
        updateShareLink: { _, shareID, request in
            let base = Share.previewSharedByMe.first { $0.id == shareID } ?? Share.previewSharedByMe[0]
            return base.applying(request, at: Date())
        },
        deleteShareLink: { _, _ in },
        shareableUsers: { _ in Share.previewShareableUsers },
        resolveShareLink: { _, token in
            ShareInfo(shareToken: token, label: "Q3 Report", isDirectory: true, sharingType: .anyone)
        },
        changeOwnPassword: { _, _, _ in },
        addOwnPassword: { _, _ in },
        fetchAuthMethods: { _ in [SignInMethod(
            id: "preview-password",
            type: SignInMethod.localPasswordType,
            provider: "Password"
        )] },
        fetchAuthStatus: { _ in AuthStatus(localEnabled: true, oidcEnabled: false) },
        fetchTwoFactorStatus: { _ in TwoFactorStatus(isEnabled: false) },
        beginTwoFactorSetup: { _ in
            TwoFactorSetup(
                secret: SampleSecret.totp,
                uri: "otpauth://totp/NextExplorer:preview?secret=JBSWY3DPEHPK3PXP&issuer=NextExplorer"
            )
        },
        confirmTwoFactorSetup: { _, _ in ["AAAAA-BBBBB", "CCCCC-DDDDD"] },
        replaceRecoveryCodes: { _, _ in ["EEEEE-FFFFF", "GGGGG-HHHHH"] },
        disableTwoFactor: { _, _ in },
        fetchAPITokens: { _ in [] },
        createAPIToken: { _, name, scope, _, _ in
            IssuedAPIToken(
                token: APIToken(id: "preview", name: name, scope: scope, createdAt: "2026-11-10T07:00:00.000Z"),
                secret: "nx_preview_0123456789abcdef"
            )
        },
        renameAPIToken: { _, id, name in APIToken(
            id: id,
            name: name,
            scope: .read,
            createdAt: "2026-11-10T07:00:00.000Z"
        ) },
        revokeAPIToken: { _, _ in },
        serverFeatures: { _ in ServerFeatures(isUserVolumesEnabled: true, isVolumeUsageEnabled: true) },
        fetchSystemSettings: { _ in
            SystemSettings(
                thumbnails: ThumbnailSettings(),
                accessRules: [
                    AccessRule(id: "r1", path: "Documents/Reports", isRecursive: true, permission: .readOnly),
                    AccessRule(id: "r2", path: "Private", isRecursive: false, permission: .hidden),
                ]
            )
        },
        updateThumbnailSettings: { _, settings in settings },
        fetchActivity: { _, _, _ in ActivityPage(isEnabled: true) },
        clearActivity: { _ in },
        fetchVersionedFiles: { _, _, _, _ in VersionedFilesPage() },
        fetchVersionedFile: { _, _ in VersionedFileDetail() },
        deleteVersionsOfFile: { _, _, _ in VersionsDeletion() },
        fetchTrashZones: { _ in [] },
        verifyTrash: { _ in [] },
        runTrashMaintenance: { _ in },
        fetchTrash: { _ in TrashListing(isEnabled: true, retentionDays: 30, items: []) },
        fetchTrashEntries: { _, itemID, path in
            TrashFolderListing(item: TrashItem(id: itemID, name: itemID, isDirectory: true), path: path, entries: [])
        },
        fetchTrashText: { _, itemID, _ in TrashText(name: itemID, content: "") },
        restoreTrash: { _, _, _, _, _ in TrashActionResult(items: []) },
        purgeTrash: { _, _, _ in TrashActionResult(items: []) },
        emptyTrash: { _ in TrashEmptySummary(purged: 0) },
        updateSystemSettings: { _, _ in SystemSettings() },
        updateAccessRules: { _, rules in rules },
        listUsers: { _ in User.previewManagedUsers },
        createUser: { _, request in
            User(
                id: UUID().uuidString,
                username: request.username ?? request.email.components(separatedBy: "@").first ?? request.email,
                email: request.email,
                displayName: request.displayName,
                roles: request.isAdmin ? [UserRole.admin] : [],
                createdAt: Date(),
                updatedAt: Date(),
                authMethods: [AuthMethod(method: SignInMethod.localPasswordType)]
            )
        },
        updateUser: { _, userID, request in
            let base = User.previewManagedUsers.first { $0.id == userID } ?? User.previewManagedUsers[0]
            return User(
                id: base.id,
                username: request.username ?? base.username,
                email: request.email ?? base.email,
                displayName: request.displayName ?? base.displayName,
                roles: request.roles ?? base.roles,
                isEmailVerified: base.isEmailVerified,
                createdAt: base.createdAt,
                updatedAt: Date(),
                authMethods: base.authMethods
            )
        },
        setUserPassword: { _, _, _ in },
        deleteUser: { _, _ in },
        resetUserSecurity: { _, _, _ in },
        userVolumes: { _, userID in UserVolume.previewVolumes(userID: userID) },
        addUserVolume: { _, userID, request in
            UserVolume(
                id: UUID().uuidString,
                userId: userID,
                label: request.label,
                path: request.path,
                accessMode: request.accessMode,
                createdAt: Date(),
                updatedAt: Date()
            )
        },
        updateUserVolume: { _, userID, volumeID, label, accessMode in
            UserVolume(
                id: volumeID,
                userId: userID,
                label: label ?? "Volume",
                path: "/srv/volumes/\(label ?? "volume")",
                accessMode: accessMode,
                createdAt: Date(),
                updatedAt: Date()
            )
        },
        removeUserVolume: { _, _, _ in },
        browseAdminDirectories: { _, path in
            let base = path ?? "/srv/volumes"
            return AdminDirectoryListing(
                current: base,
                parent: base == "/srv/volumes" ? nil : "/srv/volumes",
                directories: [
                    AdminDirectory(name: "projects", path: base + "/projects"),
                    AdminDirectory(name: "media", path: base + "/media"),
                    AdminDirectory(name: "backups", path: base + "/backups"),
                ]
            )
        }
    )
}

private func previewTransfer(_ items: [FileItem], _ destination: String) -> TransferResult {
    TransferResult(
        destination: destination,
        items: items.map { TransferResult.Entry(from: $0.id, to: "\(destination)/\($0.name)") }
    )
}

private func emptyStandIn(named name: String, in folder: String) -> URL {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(folder, isDirectory: true)
    try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let fileURL = directory.appendingPathComponent(name)
    try? Data().write(to: fileURL)
    return fileURL
}
