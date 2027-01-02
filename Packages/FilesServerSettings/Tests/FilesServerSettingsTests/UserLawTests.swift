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
struct UserLawTests {
    private nonisolated static let alice = User(id: "u1", username: TestUser.alice, email: TestUser.aliceEmail)
    private nonisolated static let bob = User(id: "u2", username: TestUser.bob, email: "bob@example.com")
    private nonisolated static let volume = UserVolume(
        id: "v1", userId: alice.id, label: SampleName.media, path: TestPath.srvMedia, accessMode: .readwrite
    )

    private nonisolated static func detail(
        _ change: (inout UserDetailFeature.State) -> Void = { _ in }
    ) -> UserDetailFeature.State {
        var state = UserDetailFeature.State(
            serverURL: TestHost.serverURL, user: alice, otherUsers: [bob], isOwnAccount: false
        )
        change(&state)
        return state
    }

    private nonisolated static let detailChanges = [
        ChangeLaw<UserDetailFeature>(
            \.profileResponse, state: detail { $0.editDisplayName = TestUser.janeName },
            path: [.saveProfileButtonTapped]
        ) { values, held in
            values.filesClient.updateUser = { _, _, _ in
                try await held()
                return alice
            }
        },
        ChangeLaw<UserDetailFeature>(
            \.rolesResponse, state: detail(), path: [.grantAdminButtonTapped, .grantAdminConfirmed]
        ) { values, held in
            values.filesClient.updateUser = { _, _, _ in
                try await held()
                return alice
            }
        },
        ChangeLaw<UserDetailFeature>(
            \.securityResetResponse,
            state: detail(),
            path: [.securityResetButtonTapped(.twoFactor), .securityResetConfirmed]
        ) { values, held in
            values.filesClient.resetUserSecurity = { _, _, _ in try await held() }
        },
        ChangeLaw<UserDetailFeature>(
            \.deleteUserResponse, state: detail(), path: [.deleteUserButtonTapped(alice), .deleteUserConfirmed]
        ) { values, held in
            values.filesClient.deleteUser = { _, _ in try await held() }
        },
    ]

    @Test(arguments: detailChanges)
    func userDetail(_ law: ChangeLaw<UserDetailFeature>) async {
        await law.check(UserDetailFeature(), failure: LawError.refused)
    }

    @Test("What was asked for the last user says nothing about the one now open", arguments: [
        StaleAnswerLaw<UserDetailFeature>(
            \.profileResponse,
            state: detail { $0.editDisplayName = TestUser.janeName },
            start: [.saveProfileButtonTapped],
            then: [.switchedTo(bob, otherUsers: [alice], isOwnAccount: false)]
        ) { values, held in
            values.filesClient.updateUser = { _, _, _ in
                try await held()
                return alice
            }
        },
        StaleAnswerLaw<UserDetailFeature>(
            \.volumes.volumesResponse,
            state: detail(),
            start: [.volumes(.load)],
            then: [.switchedTo(bob, otherUsers: [alice], isOwnAccount: false)]
        ) { values, held in
            values.filesClient.userVolumes = { _, _ in
                try await held()
                return [volume]
            }
        },
    ])
    func userSwitch(_ law: StaleAnswerLaw<UserDetailFeature>) async {
        await law.check(UserDetailFeature())
    }

    private nonisolated static func volumes(
        _ change: (inout UserVolumesFeature.State) -> Void = { _ in }
    ) -> UserVolumesFeature.State {
        var state = UserVolumesFeature.State(serverURL: TestHost.serverURL, userID: alice.id)
        state.volumes = [volume]
        state.phase = .loaded
        change(&state)
        return state
    }

    private nonisolated static let volumeChanges = [
        ChangeLaw<UserVolumesFeature>(
            \.volumeResponse,
            state: volumes {
                $0.sheet = .init(userID: alice.id, label: TestFolder.docs, selectedPath: TestPath.srv)
            },
            path: [.volumeSubmitButtonTapped]
        ) { values, held in
            values.filesClient.addUserVolume = { _, _, _ in
                try await held()
                return volume
            }
        },
        ChangeLaw<UserVolumesFeature>(
            \.volumeResponse,
            state: volumes {
                $0.sheet = .init(
                    userID: alice.id, editingVolumeID: volume.id, label: TestFolder.docs, selectedPath: TestPath.srv
                )
            },
            path: [.volumeSubmitButtonTapped]
        ) { values, held in
            values.filesClient.updateUserVolume = { _, _, _, _, _ in
                try await held()
                return volume
            }
        },
        ChangeLaw<UserVolumesFeature>(
            \.removeVolumeResponse, state: volumes(), path: [.removeVolumeButtonTapped(volume), .removeVolumeConfirmed]
        ) { values, held in
            values.filesClient.removeUserVolume = { _, _, _ in try await held() }
        },
    ]

    @Test(arguments: volumeChanges)
    func userVolumes(_ law: ChangeLaw<UserVolumesFeature>) async {
        await law.check(UserVolumesFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<UserVolumesFeature>(
            \.volumesResponse, state: volumes(), load: .load, keeps: { $0.volumes }
        ) { values, held in
            values.filesClient.userVolumes = { _, _ in
                try await held()
                return []
            }
        },
    ])
    func userVolumesReload(_ law: ReloadLaw<UserVolumesFeature>) async {
        await law.check(UserVolumesFeature(), failure: LawError.refused)
    }

    private nonisolated static func list(
        _ change: (inout UserManagementFeature.State) -> Void = { _ in }
    ) -> UserManagementFeature.State {
        var state = UserManagementFeature.State(serverURL: TestHost.serverURL, currentUserID: "me")
        state.users = [alice, bob]
        state.phase = .loaded
        change(&state)
        return state
    }

    private nonisolated static let listChanges = [
        ChangeLaw<UserManagementFeature>(
            \.createResponse,
            state: list { $0.createSheet = .init(email: TestUser.joeEmail, password: "long enough") },
            path: [.createSubmitButtonTapped]
        ) { values, held in
            values.filesClient.createUser = { _, _ in
                try await held()
                return alice
            }
        },
        ChangeLaw<UserManagementFeature>(
            \.passwordResponse,
            state: list {
                $0.passwordSheet = .init(
                    userID: alice.id, userLabel: alice.username, hasExistingPassword: true, password: "long enough"
                )
            },
            path: [.passwordSubmitButtonTapped]
        ) { values, held in
            values.filesClient.setUserPassword = { _, _, _ in try await held() }
        },
    ]

    @Test(arguments: listChanges)
    func userList(_ law: ChangeLaw<UserManagementFeature>) async {
        await law.check(UserManagementFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<UserManagementFeature>(
            \.usersResponse, state: list(), load: .refreshRequested, keeps: { $0.users }
        ) { values, held in
            values.filesClient.serverFeatures = { _ in ServerFeatures() }
            values.filesClient.listUsers = { _ in
                try await held()
                return []
            }
        },
    ])
    func userListReload(_ law: ReloadLaw<UserManagementFeature>) async {
        await law.check(UserManagementFeature(), failure: LawError.refused)
    }

    @Test(arguments: [
        ReloadLaw<UserVolumesFeature>(
            \.volumeBrowseFailed,
            state: volumes { $0.sheet = .init(userID: alice.id) },
            load: .volumeBrowseRequested(nil),
            retry: .volumeBrowseRetryButtonTapped
        ) { values, held in
            values.filesClient.browseAdminDirectories = { _, _ in
                try await held()
                throw LawError.refused
            }
        },
    ])
    func volumeFolders(_ law: ReloadLaw<UserVolumesFeature>) async {
        await law.check(UserVolumesFeature(), failure: LawError.refused)
    }
}
