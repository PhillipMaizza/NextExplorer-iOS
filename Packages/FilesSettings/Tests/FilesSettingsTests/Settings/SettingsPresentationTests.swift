import ClientCertificateFeature
import ComposableArchitecture
import CoreModels
import FilesClient
@testable import FilesServerSettings
@testable import FilesSettings
import FilesSettingsTestSupport
import Foundation
import NetworkClient
import Testing
import TestUtils

@Suite(.isolatedDependencies)
@MainActor
struct SettingsPresentationTests: SettingsFeatureTestSupport {
    struct PresentCase: Sendable, CustomStringConvertible {
        let description: String
        let tap: SettingsFeature.Action
        let dismiss: SettingsFeature.Action
        let present: @Sendable (inout SettingsFeature.State, URL) -> Void
        let clear: @Sendable (inout SettingsFeature.State) -> Void
    }

    @Test(arguments: [
        PresentCase(
            description: "user management",
            tap: .admin(.paneOpened(.users)),
            dismiss: .admin(.userManagement(.dismiss)),
            present: { $0.admin.userManagement = UserManagementFeature.State(serverURL: $1, currentUserID: "1") },
            clear: { $0.admin.userManagement = nil }
        ),
        PresentCase(
            description: "change password",
            tap: .security(.changePasswordButtonTapped),
            dismiss: .security(.changePassword(.dismiss)),
            present: { $0.security.changePassword = ChangePasswordFeature.State(serverURL: $1) },
            clear: { $0.security.changePassword = nil }
        ),
        PresentCase(
            description: "two factor",
            tap: .security(.twoFactorButtonTapped),
            dismiss: .security(.twoFactor(.dismiss)),
            present: { $0.security.twoFactor = TwoFactorFeature.State(serverURL: $1) },
            clear: { $0.security.twoFactor = nil }
        ),
        PresentCase(
            description: "api tokens",
            tap: .security(.apiTokensButtonTapped),
            dismiss: .security(.apiTokens(.dismiss)),
            present: { $0.security.apiTokens = APITokensFeature.State(serverURL: $1, isPasswordRequired: true) },
            clear: { $0.security.apiTokens = nil }
        ),
        PresentCase(
            description: "account settings",
            tap: .accountSettingsButtonTapped,
            dismiss: .categoryPathChanged([]),
            present: { state, _ in state.categoryPath = [.accounts] },
            clear: { $0.categoryPath = [] }
        ),
    ])
    func tappingARowPresentsItAndDismissingClearsIt(_ testCase: PresentCase) async {
        let store = makeStore()

        await store.send(testCase.tap) { testCase.present(&$0, serverURL) }
        await store.send(testCase.dismiss) { testCase.clear(&$0) }
    }

    @Test
    func userManagementIsSeededFromTheSession() async {
        let store = makeStore(state: makeState(user: User(
            id: "admin-1",
            username: TestUser.boss,
            email: TestUser.bossEmail,
            roles: [TestRole.admin]
        )))

        await store.send(.admin(.paneOpened(.users))) {
            $0.admin.userManagement = UserManagementFeature.State(serverURL: serverURL, currentUserID: "admin-1")
        }
    }

    struct AdminPageCase: Sendable, CustomStringConvertible {
        let description: String
        let tap: SettingsFeature.Action
        let isOpen: @Sendable (SettingsFeature.State) -> Bool
        let open: @Sendable (inout SettingsFeature.State, URL) -> Void
    }

    nonisolated static let adminPages = [
        AdminPageCase(
            description: "server details",
            tap: .admin(.paneOpened(.branding)),
            isOpen: { $0.admin.serverDetails != nil },
            open: { $0.admin.serverDetails = ServerDetailsFeature.State(serverURL: $1, branding: Branding()) }
        ),
        AdminPageCase(
            description: "thumbnails",
            tap: .admin(.paneOpened(.thumbnails)),
            isOpen: { $0.admin.thumbnailSettings != nil },
            open: { $0.admin.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "access rules",
            tap: .admin(.paneOpened(.accessRules)),
            isOpen: { $0.admin.accessRules != nil },
            open: { $0.admin.accessRules = AccessRulesFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "uploads",
            tap: .admin(.paneOpened(.uploads)),
            isOpen: { $0.admin.uploadSettings != nil },
            open: { $0.admin.uploadSettings = UploadSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "ffmpeg",
            tap: .admin(.paneOpened(.ffmpeg)),
            isOpen: { $0.admin.ffmpegSettings != nil },
            open: { $0.admin.ffmpegSettings = FFmpegSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "search index",
            tap: .admin(.paneOpened(.searchIndex)),
            isOpen: { $0.admin.searchIndexSettings != nil },
            open: { $0.admin.searchIndexSettings = SearchIndexSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "folder size",
            tap: .admin(.paneOpened(.folderSize)),
            isOpen: { $0.admin.folderSizeSettings != nil },
            open: { $0.admin.folderSizeSettings = FolderSizeSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "activity log",
            tap: .admin(.paneOpened(.activity)),
            isOpen: { $0.admin.activityLog != nil },
            open: { $0.admin.activityLog = ActivityLogFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "server tools",
            tap: .admin(.paneOpened(.serverTools)),
            isOpen: { $0.admin.serverTools != nil },
            open: { $0.admin.serverTools = ServerToolsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "trash",
            tap: .admin(.paneOpened(.trash)),
            isOpen: { $0.admin.trashSettings != nil },
            open: { $0.admin.trashSettings = TrashSettingsFeature.State(serverURL: $1) }
        ),
        AdminPageCase(
            description: "versioned files",
            tap: .admin(.paneOpened(.versions)),
            isOpen: { $0.admin.versionedFiles != nil },
            open: { $0.admin.versionedFiles = VersionedFilesFeature.State(serverURL: $1) }
        ),
    ]

    @Test(arguments: adminPages)
    func aNonAdminCannotOpenAnAdminSettingsPage(_ page: AdminPageCase) async {
        let store = makeStore()

        await store.send(page.tap)

        #expect(!page.isOpen(store.state))
    }

    @Test(arguments: adminPages)
    func anAdminOpensAnAdminSettingsPage(_ page: AdminPageCase) async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(page.tap) { page.open(&$0, serverURL) }
    }

    @Test
    func serverDetailsOpensSeededFromTheSharedBranding() async {
        let state = makeState(user: admin)
        state.$branding.withLock { $0 = Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath) }
        let store = makeStore(state: state)

        await store.send(.admin(.paneOpened(.branding))) {
            $0.admin.serverDetails = ServerDetailsFeature.State(
                serverURL: serverURL,
                branding: Branding(appName: TestFolder.rivendell, appLogoUrl: Branding.defaultLogoPath)
            )
        }
    }

    @Test
    func pushingAnAdminCategoryOpensItsPaneAndPoppingOpensNothing() async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(.categoryPathChanged([.thumbnails])) { $0.categoryPath = [.thumbnails] }
        await store.receive(\.admin.paneOpened) {
            $0.admin.thumbnailSettings = ThumbnailSettingsFeature.State(serverURL: serverURL)
        }
        await store.send(.categoryPathChanged([])) { $0.categoryPath = [] }
    }

    @Test
    func pushingACategoryWithoutAPaneOpensNothing() async {
        let store = makeStore(state: makeState(user: admin))

        await store.send(.categoryPathChanged([.files])) { $0.categoryPath = [.files] }
    }
}
