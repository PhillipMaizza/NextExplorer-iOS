import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
@testable import FilesServerSettings
import FilesSupportTestSupport
import Foundation
import Localization
import Testing
import TestUtils

enum UserManagementCall: Equatable, Sendable {
    case updateUser(id: String, request: UpdateUserRequest)
    case deleteUser(id: String)
    case resetSecurity(userID: String, reset: UserSecurityReset)
    case createUser(CreateUserRequest)
    case setPassword(userID: String, password: String)
    case addVolume(userID: String, request: AddUserVolumeRequest)
    case updateVolume(userID: String, volumeID: String, label: String?, mode: ShareAccessMode)
    case removeVolume(userID: String, volumeID: String)
}

@MainActor
protocol UserManagementTestSupport {
    var calls: LockIsolated<[UserManagementCall]> { get }
    var listCalls: LockIsolated<Int> { get }
    var featureCalls: LockIsolated<Int> { get }
    var volumeLoads: LockIsolated<[String]> { get }
}

extension UserManagementTestSupport {
    typealias Store = TestStoreOf<UserManagementFeature>
    typealias State = UserManagementFeature.State

    typealias Call = UserManagementCall

    var serverURL: URL {
        SettingsTestSupport.serverURL
    }

    var projects: UserVolume {
        UserVolume(
            id: TestETag.first,
            userId: "2",
            label: SampleName.projects,
            path: TestPath.srvProjects,
            accessMode: .readwrite
        )
    }

    var media: UserVolume {
        UserVolume(id: "v9", userId: "2", label: SampleName.media, path: TestPath.srvMedia, accessMode: .readonly)
    }

    func makeUser(
        id: String,
        admin: Bool = false,
        password: Bool = true,
        oidc: Bool = false,
        lockedUntil: Date? = nil,
        twoFactor: Bool = false
    ) -> User {
        var methods: [AuthMethod] = []
        if password {
            methods.append(AuthMethod(method: "local_password"))
        }
        if oidc {
            methods.append(AuthMethod(method: "oidc", provider: "Authentik"))
        }
        return User(
            id: id,
            username: "user\(id)",
            email: "user\(id)@example.com",
            displayName: "User \(id)",
            roles: admin ? [TestRole.admin] : [],
            authMethods: methods,
            lockedUntil: lockedUntil,
            isTwoFactorEnabled: twoFactor
        )
    }

    func detailState(
        of user: User,
        in state: State,
        volumes: [UserVolume]? = nil
    ) -> UserDetailFeature.State {
        var detail = UserDetailFeature.State(
            serverURL: serverURL,
            user: user,
            otherUsers: state.otherUsers(than: user.id),
            isOwnAccount: user.id == state.currentUserID
        )
        if let volumes {
            detail.volumes.volumes = IdentifiedArray(uniqueElements: volumes)
            detail.volumes.phase = .loaded
        }
        return detail
    }

    /// A loaded list, optionally with a user's detail open and its form seeded as `userButtonTapped` does.
    func loadedState(
        _ users: [User],
        detail: String? = nil,
        isVolumesEnabled: Bool = false,
        volumes: [UserVolume]? = nil
    ) -> State {
        var state = State(serverURL: serverURL, currentUserID: "me")
        state.users = IdentifiedArray(uniqueElements: users)
        state.phase = .loaded
        state.isUserVolumesEnabled = isVolumesEnabled
        if let detail, let user = state.users[id: detail] {
            state.detail = detailState(of: user, in: state, volumes: volumes)
        }
        return state
    }

    func makeStore(
        _ state: State,
        users: @escaping @Sendable () async throws -> [User] = { throw FilesClientError.offline },
        features: @escaping @Sendable () async throws -> ServerFeatures = { throw FilesClientError.offline },
        volumes: @escaping @Sendable (String) async throws -> [UserVolume] = { _ in throw FilesClientError.offline },
        updateUser: @escaping @Sendable () async throws -> User = { throw FilesClientError.offline },
        deleteUser: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        resetSecurity: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        createUser: @escaping @Sendable () async throws -> User = { throw FilesClientError.offline },
        setPassword: @escaping @Sendable () async throws -> Void = { throw FilesClientError.offline },
        addVolume: @escaping @Sendable () async throws -> UserVolume = { throw FilesClientError.offline },
        updateVolume: @escaping @Sendable () async throws -> UserVolume = { throw FilesClientError.offline },
        removeVolume: @escaping @Sendable (String) async throws -> Void = { _ in throw FilesClientError.offline }
    ) -> Store {
        let calls = calls
        return TestStore(initialState: state) {
            UserManagementFeature()
        } withDependencies: {
            installReads(&$0.filesClient, users: users, features: features, volumes: volumes)
            $0.filesClient.updateUser = { _, id, request in
                calls.withValue { $0.append(.updateUser(id: id, request: request)) }
                return try await updateUser()
            }
            $0.filesClient.deleteUser = { _, id in
                calls.withValue { $0.append(.deleteUser(id: id)) }
                try await deleteUser()
            }
            $0.filesClient.resetUserSecurity = { _, id, reset in
                calls.withValue { $0.append(.resetSecurity(userID: id, reset: reset)) }
                try await resetSecurity()
            }
            $0.filesClient.createUser = { _, request in
                calls.withValue { $0.append(.createUser(request)) }
                return try await createUser()
            }
            $0.filesClient.setUserPassword = { _, userID, password in
                calls.withValue { $0.append(.setPassword(userID: userID, password: password)) }
                try await setPassword()
            }
            installVolumeWrites(
                &$0.filesClient,
                add: addVolume,
                update: updateVolume,
                remove: removeVolume
            )
        }
    }

    func installReads(
        _ client: inout FilesClient,
        users: @escaping @Sendable () async throws -> [User],
        features: @escaping @Sendable () async throws -> ServerFeatures,
        volumes: @escaping @Sendable (String) async throws -> [UserVolume]
    ) {
        let listCalls = listCalls
        let featureCalls = featureCalls
        let volumeLoads = volumeLoads
        client.listUsers = { _ in
            listCalls.withValue { $0 += 1 }
            return try await users()
        }
        client.serverFeatures = { _ in
            featureCalls.withValue { $0 += 1 }
            return try await features()
        }
        client.userVolumes = { _, userID in
            volumeLoads.withValue { $0.append(userID) }
            return try await volumes(userID)
        }
    }

    func installVolumeWrites(
        _ client: inout FilesClient,
        add: @escaping @Sendable () async throws -> UserVolume,
        update: @escaping @Sendable () async throws -> UserVolume,
        remove: @escaping @Sendable (String) async throws -> Void
    ) {
        let calls = calls
        client.addUserVolume = { _, userID, request in
            calls.withValue { $0.append(.addVolume(userID: userID, request: request)) }
            return try await add()
        }
        client.updateUserVolume = { _, userID, volumeID, label, mode in
            calls
                .withValue { $0.append(.updateVolume(userID: userID, volumeID: volumeID, label: label, mode: mode))
                }
            return try await update()
        }
        client.removeUserVolume = { _, userID, volumeID in
            try await remove(volumeID)
            calls.withValue { $0.append(.removeVolume(userID: userID, volumeID: volumeID)) }
        }
    }
}

extension UserManagementTestSupport {
    func receiveVolumeToast(_ store: TestStoreOf<UserManagementFeature>, _ message: String, serial: Int) async {
        await store.receive(\.detail.presented.volumes.delegate.toast)
        await store.receive(\.detail.presented.delegate.toast) { $0.toast = DSToastNotice(message, serial: serial) }
    }
}
