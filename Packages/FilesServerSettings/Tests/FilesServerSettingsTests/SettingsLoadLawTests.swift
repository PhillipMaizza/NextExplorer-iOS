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
struct SettingsLoadLawTests {
    @Test(arguments: [
        ReloadLaw<APITokensFeature>(
            \.listResponse,
            state: APITokensFeature.State(serverURL: TestHost.serverURL),
            load: .task
        ) { values, held in
            values.filesClient.fetchAPITokens = { _ in
                try await held()
                return []
            }
        },
    ])
    func apiTokens(_ law: ReloadLaw<APITokensFeature>) async {
        await law.check(APITokensFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<ActivityLogFeature>(
            \.pageResponse,
            state: ActivityLogFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.fetchSystemSettings = { _ in settings }
            values.filesClient.fetchActivity = { _, _, _ in
                try await held()
                return ActivityPage()
            }
        },
        ReloadLaw<ActivityLogFeature>(
            \.settingsResponse,
            state: ActivityLogFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.fetchActivity = { _, _, _ in ActivityPage() }
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
    ])
    func activityLog(_ law: ReloadLaw<ActivityLogFeature>) async {
        await law.check(ActivityLogFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<TrashSettingsFeature>(
            \.settingsResponse,
            state: TrashSettingsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.listUsers = { _ in [] }
            values.filesClient.fetchTrashZones = { _ in [] }
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
        ReloadLaw<TrashSettingsFeature>(
            \.zonesResponse,
            state: TrashSettingsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.listUsers = { _ in [] }
            values.filesClient.fetchSystemSettings = { _ in settings }
            values.filesClient.fetchTrashZones = { _ in
                try await held()
                return []
            }
        },
    ])
    func trash(_ law: ReloadLaw<TrashSettingsFeature>) async {
        await law.check(TrashSettingsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<ServerToolsFeature>(
            \.loadResponse,
            state: ServerToolsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.fetchCapabilities = { _ in
                try await held()
                return []
            }
        },
    ])
    func serverTools(_ law: ReloadLaw<ServerToolsFeature>) async {
        await law.check(ServerToolsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<ThumbnailSettingsFeature>(
            \.settingsResponse,
            state: ThumbnailSettingsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
    ])
    func thumbnails(_ law: ReloadLaw<ThumbnailSettingsFeature>) async {
        await law.check(ThumbnailSettingsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<TwoFactorFeature>(
            \.statusResponse,
            state: TwoFactorFeature.State(serverURL: TestHost.serverURL),
            load: .task,
            retry: .retryButtonTapped
        ) { values, held in
            values.filesClient.fetchTwoFactorStatus = { _ in
                try await held()
                return TwoFactorStatus(isEnabled: false)
            }
        },
    ])
    func twoFactor(_ law: ReloadLaw<TwoFactorFeature>) async {
        await law.check(TwoFactorFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<UploadSettingsFeature>(
            \.loadResponse,
            state: UploadSettingsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
    ])
    func uploads(_ law: ReloadLaw<UploadSettingsFeature>) async {
        await law.check(UploadSettingsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<FFmpegSettingsFeature>(
            \.loadResponse,
            state: FFmpegSettingsFeature.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.fetchCapabilities = { _ in [] }
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
    ])
    func ffmpeg(_ law: ReloadLaw<FFmpegSettingsFeature>) async {
        await law.check(FFmpegSettingsFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<ExcludedPathsSettingsFeature<FolderSizeSection>>(
            \.loadResponse,
            state: ExcludedPathsSettingsFeature<FolderSizeSection>.State(serverURL: TestHost.serverURL),
            load: .onAppear
        ) { values, held in
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.fetchSystemSettings = { _ in
                try await held()
                return settings
            }
        },
    ])
    func folderSizes(_ law: ReloadLaw<ExcludedPathsSettingsFeature<FolderSizeSection>>) async {
        await law.check(ExcludedPathsSettingsFeature(), failure: LawError.refused)
    }

    private nonisolated static let settings = SystemSettings(
        thumbnails: ThumbnailSettings(), accessRules: [], uploads: UploadSettings(), activity: ActivitySettings()
    )
}
