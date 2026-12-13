#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    import Foundation
    import NXTFoundation

    extension UITestSupport {
        private typealias Fixture = UITestFixture

        static func installServerSettingsMocks(into client: inout FilesClient) {
            let base = client.fetchSystemSettings
            let saved = LockIsolated<SystemSettings?>(nil)
            @Sendable func current(_ serverURL: URL) async throws -> SystemSettings {
                if let settings = saved.value {
                    return settings
                }
                let settings = try await seededSettings(base(serverURL))
                saved.setValue(settings)
                return settings
            }
            client.fetchSystemSettings = { serverURL in try await current(serverURL) }
            client.updateSystemSettings = { serverURL, patch in
                let settings = try await mergedSettings(current(serverURL), patch: patch)
                saved.setValue(settings)
                return settings
            }
            client.updateThumbnailSettings = { serverURL, thumbnails in
                var settings = try await current(serverURL)
                settings.thumbnails = thumbnails
                let kept = settings
                saved.setValue(kept)
                return thumbnails
            }
            client.updateAccessRules = { serverURL, updated in
                var settings = try await current(serverURL)
                settings.accessRules = updated
                let kept = settings
                saved.setValue(kept)
                return updated
            }
        }

        private static func seededSettings(_ loaded: SystemSettings) -> SystemSettings {
            typealias Rule = Fixture.AccessRulePath
            typealias Excluded = Fixture.ExcludedPath
            let environment = [Excluded.environmentGit.rawValue]
            var settings = loaded
            settings.accessRules = Rule.allCases.map { rule in
                AccessRule(id: rule.id, path: rule.rawValue, isRecursive: rule.isRecursive, permission: rule.permission)
            }
            settings.activity = ActivitySettings(isEnabled: true)
            settings.thumbnails = settings.thumbnails ?? ThumbnailSettings()
            settings.uploads = settings.uploads ?? UploadSettings(
                isChunkedEnabled: true,
                isChunkedAutoFallback: true
            )
            settings.ffmpeg = settings.ffmpeg ?? FFmpegSettings(
                ffmpegPath: Fixture.ToolPath.ffmpeg.rawValue,
                ffprobePath: Fixture.ToolPath.ffprobe.rawValue
            )
            settings.searchIndex = settings.searchIndex ?? SearchIndexSettings(
                isEnabled: true,
                excluded: ExcludedPaths(
                    paths: [Excluded.backups.rawValue, Excluded.nodeModules.rawValue],
                    environmentPaths: environment
                )
            )
            settings.folderSize = settings.folderSize ?? FolderSizeSettings(
                mode: .shallow,
                excluded: ExcludedPaths(paths: [Excluded.rawMedia.rawValue], environmentPaths: environment)
            )
            settings.trash = settings.trash ?? TrashSettings()
            settings.versions = settings.versions ?? VersionsSettings()
            return settings
        }

        private static func mergedSettings(_ current: SystemSettings, patch: SystemSettingsPatch) -> SystemSettings {
            var settings = current
            settings.uploads = patch.uploads ?? settings.uploads
            settings.activity = patch.activity ?? settings.activity
            settings.trash = patch.trash ?? settings.trash
            settings.versions = patch.versions ?? settings.versions
            if let ffmpeg = patch.ffmpeg, let old = settings.ffmpeg {
                settings.ffmpeg = FFmpegSettings(
                    ffmpegPath: ffmpeg.ffmpegPath ?? old.ffmpegPath,
                    ffprobePath: ffmpeg.ffprobePath ?? old.ffprobePath
                )
            }
            if let index = patch.searchIndex, let old = settings.searchIndex {
                settings.searchIndex = SearchIndexSettings(
                    isEnabled: index.isEnabled ?? old.isEnabled,
                    excluded: ExcludedPaths(
                        paths: index.excludedPaths ?? old.excluded.paths,
                        environmentPaths: old.excluded.environmentPaths
                    )
                )
            }
            if let sizes = patch.folderSize, let old = settings.folderSize {
                settings.folderSize = FolderSizeSettings(
                    mode: sizes.mode ?? old.mode,
                    excluded: ExcludedPaths(
                        paths: sizes.excludedPaths ?? old.excluded.paths,
                        environmentPaths: old.excluded.environmentPaths
                    )
                )
            }
            return settings
        }

        static func installTrashZoneMocks(into client: inout FilesClient, now: Date) {
            typealias Zone = Fixture.TrashZoneName
            let gib = TrashSettings.bytesPerGiB
            let pass = TrashPass(
                at: ServerTimestamp.string(from: now.addingTimeInterval(-2 * TimeInterval.hour)),
                purged: 3
            )
            let zones = Zone.allCases.map { zone in trashZone(zone, pass: pass) }
            let personal = TrashZone(
                id: "zone-personal-\(Fixture.ManagedUser.jamie)",
                kind: .personal,
                name: Fixture.ManagedUser.jamie.id,
                itemCount: 2,
                usedBytes: 12 * ByteSize.mebibyte,
                versionCount: 3,
                versionBytes: 2 * ByteSize.mebibyte,
                budgetBytes: 5 * gib,
                freeBytes: 60 * gib,
                lastPass: pass
            )
            client.fetchTrashZones = { _ in zones + [personal] }
        }

        private static func trashZone(_ zone: Fixture.TrashZoneName, pass: TrashPass) -> TrashZone {
            let gib = TrashSettings.bytesPerGiB
            return switch zone {
            case .media:
                TrashZone(
                    id: "zone-\(zone)",
                    name: zone.rawValue,
                    itemCount: 14,
                    usedBytes: 3 * gib,
                    versionCount: 6,
                    versionBytes: 120 * ByteSize.mebibyte,
                    budgetBytes: 50 * gib,
                    freeBytes: 410 * gib,
                    lastPass: pass,
                    events: [TrashEvent(
                        id: "event-media-1",
                        kind: "evicted",
                        itemName: Fixture.File.allCases[0].name,
                        createdAt: pass.at
                    )]
                )
            case .projects:
                TrashZone(
                    id: "zone-\(zone)",
                    name: zone.rawValue,
                    itemCount: 5,
                    usedBytes: 640 * ByteSize.mebibyte,
                    versionCount: 9,
                    versionBytes: 48 * ByteSize.mebibyte,
                    budgetBytes: 20 * gib,
                    freeBytes: 180 * gib,
                    lastPass: pass
                )
            case .backupDisk:
                TrashZone(id: "zone-\(zone)", name: zone.rawValue, isAvailable: false, reason: .missing)
            }
        }
    }
#endif
