import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import ReducerLaws
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct ServerSettingsLawTests {
    private nonisolated static let token = APIToken(
        id: "t1", name: "Backup", scope: .read, createdAt: TestValue.timestampNov10
    )

    private nonisolated static func tokens(_ dialog: APITokensFeature.Dialog? = nil) -> APITokensFeature.State {
        var state = APITokensFeature.State(serverURL: TestHost.serverURL, phase: .loaded, tokens: [token])
        state.dialog = dialog
        return state
    }

    private nonisolated static let tokenChanges = [
        ChangeLaw<APITokensFeature>(
            \.createResponse,
            state: tokens(.create(.init(name: "New", password: TestUser.alice))),
            path: [.createSubmitted]
        ) { values, held in
            values.filesClient.createAPIToken = { _, _, _, _, _ in
                try await held()
                throw LawError.refused
            }
        },
        ChangeLaw<APITokensFeature>(
            \.renameResponse,
            state: tokens(.rename(.init(id: token.id, name: "Other"))),
            path: [.renameSubmitted],
            retry: [.retryChangeButtonTapped]
        ) { values, held in
            values.filesClient.renameAPIToken = { _, _, _ in
                try await held()
                return token
            }
        },
        ChangeLaw<APITokensFeature>(
            \.revokeResponse,
            state: tokens(),
            path: [.revokeButtonTapped(token), .revokeConfirmed]
        ) { values, held in
            values.filesClient.revokeAPIToken = { _, _ in try await held() }
        },
    ]

    @Test(arguments: tokenChanges)
    func apiTokens(_ law: ChangeLaw<APITokensFeature>) async {
        await law.check(APITokensFeature(), failure: LawError.refused)
    }

    private nonisolated static let echoed = SystemSettings(
        thumbnails: ThumbnailSettings(), accessRules: [rule], uploads: UploadSettings(), activity: ActivitySettings()
    )
    private nonisolated static let rule = AccessRule(
        id: "r1", path: TestPath.documentsWork, isRecursive: true, permission: .readOnly
    )

    private nonisolated static func activityLog(retention: String? = nil) -> ActivityLogFeature.State {
        var state = ActivityLogFeature.State(serverURL: TestHost.serverURL)
        state.phase = .loaded
        state.settingsStatus = .ready
        state.loadedSettings = ActivitySettings()
        state.resetDraft()
        state.draft.retentionText = retention ?? state.draft.retentionText
        return state
    }

    @Test(arguments: [
        ChangeLaw<ActivityLogFeature>(
            \.clearResponse, state: activityLog(), path: [.clearButtonTapped, .clearConfirmed]
        ) { values, held in
            values.filesClient.clearActivity = { _ in try await held() }
        },
        ChangeLaw<ActivityLogFeature>(
            \.saveSettingsResponse, state: activityLog(retention: "7"), path: [.saveSettingsButtonTapped]
        ) { values, held in
            values.filesClient.updateSystemSettings = { _, _ in
                try await held()
                return echoed
            }
        },
    ])
    func activityLog(_ law: ChangeLaw<ActivityLogFeature>) async {
        await law.check(ActivityLogFeature(), failure: LawError.refused)
    }

    private nonisolated static func accessRules(edited: Bool = true) -> AccessRulesFeature.State {
        var state = AccessRulesFeature.State(serverURL: TestHost.serverURL)
        state.loaded = [rule]
        state.drafts = [rule]
        state.drafts[id: rule.id]?.permission = edited ? .hidden : rule.permission
        state.phase = .loaded
        return state
    }

    @Test(arguments: [
        ChangeLaw<AccessRulesFeature>(
            \.saveResponse, state: accessRules(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.fetchSystemSettings = { _ in echoed }
            values.filesClient.updateAccessRules = { _, _ in
                try await held()
                return []
            }
        },
    ])
    func accessRules(_ law: ChangeLaw<AccessRulesFeature>) async {
        await law.check(AccessRulesFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<AccessRulesFeature>(
            \.settingsResponse, state: accessRules(), load: .onAppear, keeps: { $0.drafts }
        ) { values, held in
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return echoed
            }
        },
    ])
    func accessRulesReload(_ law: ReloadLaw<AccessRulesFeature>) async {
        await law.check(AccessRulesFeature(), failure: LawError.refused)
    }

    private nonisolated static func serverDetails() -> ServerDetailsFeature.State {
        var state = ServerDetailsFeature.State(serverURL: TestHost.serverURL, branding: Branding())
        state.nameDraft = TestFolder.rivendell
        return state
    }

    @Test(arguments: [
        ChangeLaw<ServerDetailsFeature>(
            \.saveResponse, state: serverDetails(), path: [.updateButtonTapped]
        ) { values, held in
            values.filesClient.updateBranding = { _, _, _ in
                try await held()
                return Branding()
            }
        },
    ])
    func serverDetails(_ law: ChangeLaw<ServerDetailsFeature>) async {
        await law.check(ServerDetailsFeature(), failure: LawError.refused)
    }

    private nonisolated static func thumbnails() -> ThumbnailSettingsFeature.State {
        var state = ThumbnailSettingsFeature.State(serverURL: TestHost.serverURL)
        state.form.saved(ThumbnailSettings())
        state.form.draft.isEnabled.toggle()
        return state
    }

    @Test(arguments: [
        ChangeLaw<ThumbnailSettingsFeature>(
            \.saveResponse, state: thumbnails(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateThumbnailSettings = { _, _ in
                try await held()
                return ThumbnailSettings()
            }
        },
    ])
    func thumbnails(_ law: ChangeLaw<ThumbnailSettingsFeature>) async {
        await law.check(ThumbnailSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static func uploads() -> UploadSettingsFeature.State {
        var state = UploadSettingsFeature.State(serverURL: TestHost.serverURL)
        state.form.saved(UploadSettings())
        state.form.draft.isChunkedEnabled = true
        return state
    }

    @Test(arguments: [
        ChangeLaw<UploadSettingsFeature>(
            \.saveResponse, state: uploads(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateSystemSettings = { _, _ in
                try await held()
                return echoed
            }
        },
    ])
    func uploads(_ law: ChangeLaw<UploadSettingsFeature>) async {
        await law.check(UploadSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static func ffmpeg() -> FFmpegSettingsFeature.State {
        var state = FFmpegSettingsFeature.State(serverURL: TestHost.serverURL)
        state.form.saved(FFmpegSettings())
        state.form.draft.ffmpegPath = TestPath.ffmpeg
        return state
    }

    @Test(arguments: [
        ChangeLaw<FFmpegSettingsFeature>(
            \.saveResponse, state: ffmpeg(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateSystemSettings = { _, _ in
                try await held()
                return echoed
            }
        },
    ])
    func ffmpeg(_ law: ChangeLaw<FFmpegSettingsFeature>) async {
        await law.check(FFmpegSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static func folderSizes() -> ExcludedPathsSettingsFeature<FolderSizeSection>.State {
        var state = ExcludedPathsSettingsFeature<FolderSizeSection>.State(serverURL: TestHost.serverURL)
        state.loaded = FolderSizeSettings()
        state.draftPaths = [TestPath.srvMedia]
        state.phase = .loaded
        return state
    }

    @Test(arguments: [
        ChangeLaw<ExcludedPathsSettingsFeature<FolderSizeSection>>(
            \.saveResponse, state: folderSizes(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.fetchSystemSettings = { _ in echoed }
            values.filesClient.updateSystemSettings = { _, _ in
                try await held()
                return echoed
            }
        },
    ])
    func folderSizes(_ law: ChangeLaw<ExcludedPathsSettingsFeature<FolderSizeSection>>) async {
        await law.check(ExcludedPathsSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static func trash() -> TrashSettingsFeature.State {
        var state = TrashSettingsFeature.State(serverURL: TestHost.serverURL)
        state.loadedTrash = TrashSettings()
        state.trashDraft = .init(TrashSettings())
        state.trashDraft.isEnabled.toggle()
        state.phase = .loaded
        return state
    }

    private nonisolated static let trashChanges = [
        ChangeLaw<TrashSettingsFeature>(
            \.saveResponse, state: trash(), path: [.saveButtonTapped]
        ) { values, held in
            values.filesClient.updateSystemSettings = { _, _ in
                try await held()
                return echoed
            }
        },
        ChangeLaw<TrashSettingsFeature>(
            \.verifyResponse, state: trash(), path: [.verifyButtonTapped]
        ) { values, held in
            values.filesClient.verifyTrash = { _ in
                try await held()
                return []
            }
        },
        ChangeLaw<TrashSettingsFeature>(
            \.maintenanceResponse, state: trash(), path: [.maintenanceButtonTapped]
        ) { values, held in
            values.filesClient.runTrashMaintenance = { _ in try await held() }
        },
    ]

    @Test(arguments: trashChanges)
    func trash(_ law: ChangeLaw<TrashSettingsFeature>) async {
        await law.check(TrashSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static func versions() -> VersionedFilesFeature.State {
        var state = VersionedFilesFeature.State(serverURL: TestHost.serverURL)
        let file = VersionedFile(id: "f1", name: TestFile.aText, state: .live, versions: 1, bytes: 1)
        state.page = VersionedFilesPage(files: [file], total: 1, offset: 0)
        let version = FileVersion(id: "v1", size: 1, modifiedAt: MockDate.date, capturedAt: MockDate.date)
        state.details = [file.id: VersionedFileDetail(versions: [version])]
        state.phase = .loaded
        return state
    }

    @Test(arguments: [
        ChangeLaw<VersionedFilesFeature>(
            \.deleteResponse,
            state: versions(),
            path: [.deleteAllButtonTapped(fileID: "f1"), .confirmationConfirmed]
        ) { values, held in
            values.filesClient.deleteVersionsOfFile = { _, _, _ in
                try await held()
                return VersionsDeletion()
            }
        },
    ])
    func versions(_ law: ChangeLaw<VersionedFilesFeature>) async {
        await law.check(VersionedFilesFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<VersionedFilesFeature>(
            \.pageResponse, state: versions(), load: .refreshButtonTapped, keeps: { $0.files }
        ) { values, held in
            values.filesClient.listUsers = { _ in [] }
            values.filesClient.fetchVersionedFiles = { _, _, _, _ in
                try await held()
                return VersionedFilesPage()
            }
        },
    ])
    func versionsReload(_ law: ReloadLaw<VersionedFilesFeature>) async {
        await law.check(VersionedFilesFeature(), failure: LawError.refused)
    }
}
