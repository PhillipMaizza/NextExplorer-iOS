#if DEBUG
    import ComposableArchitecture
    import CoreModels
    import FilesClient
    import Foundation
    import NetworkClient

    extension UITestSupport {
        private typealias Person = UITestFixture.ManagedUser
        private typealias Fixture = UITestFixture

        private enum Age {
            static let hour: TimeInterval = 3600
            static let day: TimeInterval = 86400
        }

        /// What an admin manages, kept in memory for one app launch so each change shows in the next
        /// listing: people (one locked, one with two factor, one single sign on only), their volumes,
        /// the activity log, files with a version history and the access rules.
        static func installAdminMocks(into client: inout FilesClient, now: Date) {
            installUserMocks(into: &client, now: now)
            installActivityMocks(into: &client, now: now)
            installVersionedFileMocks(into: &client, now: now)
            installServerSettingsMocks(into: &client)
            installTrashZoneMocks(into: &client, now: now)
        }

        private static func oidcMethod(_ provider: Fixture.IdentityProvider) -> AuthMethod {
            AuthMethod(method: Fixture.SignInMethod.oidc.rawValue, provider: provider.rawValue)
        }

        private static func managedUser(_ person: Person, now: Date) -> User {
            let password = AuthMethod(method: Fixture.SignInMethod.password.rawValue)
            func user(
                createdDaysAgo: Double,
                roles: [String] = [],
                isVerified: Bool = true,
                methods: [AuthMethod],
                lockedUntil: Date? = nil,
                isTwoFactorEnabled: Bool = false
            ) -> User {
                User(
                    id: person.id,
                    username: person.username,
                    email: person.email,
                    displayName: person.displayName,
                    roles: roles,
                    isEmailVerified: isVerified,
                    createdAt: now.addingTimeInterval(-createdDaysAgo * Age.day),
                    updatedAt: now,
                    authMethods: methods,
                    lockedUntil: lockedUntil,
                    isTwoFactorEnabled: isTwoFactorEnabled
                )
            }
            return switch person {
            case .jamie:
                user(createdDaysAgo: 30, methods: [
                    password,
                    oidcMethod(.authentik),
                ])
            case .sam:
                user(createdDaysAgo: 5, isVerified: false, methods: [oidcMethod(.google)])
            case .riley:
                user(createdDaysAgo: 60, methods: [password], lockedUntil: now.addingTimeInterval(Age.hour))
            case .morgan:
                user(createdDaysAgo: 120, roles: [UserRole.admin], methods: [password], isTwoFactorEnabled: true)
            }
        }

        private static func installUserMocks(into client: inout FilesClient, now: Date) {
            let users = LockIsolated([UITestSupport.user] + Person.allCases.map { managedUser($0, now: now) })
            let volumes = LockIsolated([String: [UserVolume]]())
            installUserEditMocks(into: &client, users: users, volumes: volumes, now: now)
            installVolumeMocks(into: &client, volumes: volumes, now: now)
        }

        private static func createdUser(_ request: CreateUserRequest, id: String, now: Date) -> User {
            User(
                id: id,
                username: request.username ?? request.email.components(separatedBy: "@").first ?? request.email,
                email: request.email,
                displayName: request.displayName,
                roles: request.isAdmin ? [UserRole.admin] : [],
                createdAt: now,
                updatedAt: now,
                authMethods: [AuthMethod(method: Fixture.SignInMethod.password.rawValue)]
            )
        }

        private static func installUserEditMocks(
            into client: inout FilesClient,
            users: LockIsolated<[User]>,
            volumes: LockIsolated<[String: [UserVolume]]>,
            now: Date
        ) {
            let nextUser = LockIsolated(1)
            let notFound = FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
            client.listUsers = { _ in users.value }
            client.createUser = { _, request in
                let id = nextUser.withValue { next in
                    defer { next += 1 }
                    return "user-added-\(next)"
                }
                let user = createdUser(request, id: id, now: now)
                users.withValue { $0.append(user) }
                return user
            }
            client.updateUser = { _, userID, request in
                try users.replace(userID, orThrow: notFound) { old in
                    old.rebuilt(
                        now: now,
                        username: request.username,
                        email: request.email,
                        displayName: request.displayName,
                        roles: request.roles
                    )
                }
            }
            client.setUserPassword = { _, userID, _ in
                guard users.value.contains(where: { $0.id == userID }) else { throw notFound }
            }
            client.deleteUser = { _, userID in
                users.withValue { $0.removeAll { $0.id == userID } }
                volumes.withValue { $0[userID] = nil }
            }
            client.resetUserSecurity = { _, userID, reset in
                _ = try users.replace(userID, orThrow: notFound) { old in
                    old.rebuilt(
                        now: now,
                        clearsLock: reset == .lock,
                        isTwoFactorEnabled: reset == .twoFactor ? false : nil
                    )
                }
            }
        }

        private static func seededVolumes(_ userID: String, now: Date) -> [UserVolume] {
            Fixture.ManagedVolume.allCases.map { volume in
                UserVolume(
                    id: "\(userID)-\(volume)",
                    userId: userID,
                    label: volume.rawValue,
                    path: volume.path,
                    accessMode: volume == .archive ? .readonly : .readwrite,
                    createdAt: now,
                    updatedAt: now
                )
            }
        }

        private static func installVolumeMocks(
            into client: inout FilesClient,
            volumes: LockIsolated<[String: [UserVolume]]>,
            now: Date
        ) {
            let nextVolume = LockIsolated(1)
            client.userVolumes = { _, userID in
                volumes.withValue { $0[userID, default: seededVolumes(userID, now: now)] }
            }
            client.addUserVolume = { _, userID, request in
                let id = nextVolume.withValue { next in
                    defer { next += 1 }
                    return "volume-added-\(next)"
                }
                let volume = UserVolume(
                    id: id,
                    userId: userID,
                    label: request.label,
                    path: request.path,
                    accessMode: request.accessMode,
                    createdAt: now,
                    updatedAt: now
                )
                volumes.withValue { all in
                    all[userID] = (all[userID] ?? seededVolumes(userID, now: now)) + [volume]
                }
                return volume
            }
            installVolumeEditMocks(into: &client, volumes: volumes, now: now)
        }

        private static func installVolumeEditMocks(
            into client: inout FilesClient,
            volumes: LockIsolated<[String: [UserVolume]]>,
            now: Date
        ) {
            let notFound = FilesClientError.server(statusCode: HTTPStatus.notFound.rawValue)
            client.updateUserVolume = { _, userID, volumeID, label, accessMode in
                try volumes.withValue { all in
                    var list = all[userID] ?? seededVolumes(userID, now: now)
                    guard let index = list.firstIndex(where: { $0.id == volumeID }) else { throw notFound }
                    let old = list[index]
                    list[index] = UserVolume(
                        id: old.id,
                        userId: userID,
                        label: label ?? old.label,
                        path: old.path,
                        accessMode: accessMode,
                        createdAt: old.createdAt,
                        updatedAt: now
                    )
                    all[userID] = list
                    return list[index]
                }
            }
            client.removeUserVolume = { _, userID, volumeID in
                volumes.withValue { all in
                    let current = all[userID] ?? seededVolumes(userID, now: now)
                    all[userID] = current.filter { $0.id != volumeID }
                }
            }
        }

        private static func installActivityMocks(into client: inout FilesClient, now: Date) {
            typealias Action = Fixture.ActivityAction
            let actors = [Person.jamie, .sam, .riley, .morgan]
            let seed = Action.allCases.enumerated().flatMap { index, action in
                [ActivityOutcome.ok, .refused].map { outcome in
                    let person = actors[index % actors.count]
                    let age = Double(index * 2 + (outcome == .ok ? 0 : 1)) * Age.hour
                    return ActivityEvent(
                        id: "activity-\(action)-\(outcome.rawValue)",
                        at: ServerTimestamp.string(from: now.addingTimeInterval(-age)),
                        action: action.rawValue,
                        outcome: outcome,
                        actor: person.username,
                        target: Fixture.File.allCases[index % Fixture.File.allCases.count].name
                    )
                }
            }
            let events = LockIsolated(seed)
            client.fetchActivity = { _, filter, _ in
                let query = filter.query.trimmingCharacters(in: .whitespaces).lowercased()
                let shown = events.value.filter { event in
                    (filter.action.map { $0 == event.action } ?? true)
                        && (filter.outcome.map { $0 == event.outcome } ?? true)
                        && (query.isEmpty || [event.actor, event.target]
                            .compactMap { $0?.lowercased() }
                            .contains { $0.contains(query) })
                }
                return ActivityPage(events: shown, isEnabled: true, actions: Action.allCases.map(\.rawValue))
            }
            client.clearActivity = { _ in events.setValue([]) }
        }

        private static let versionSize: Int64 = 24 * 1024

        private static let versionedZones = Fixture.TrashZoneName.allCases.map {
            VersionedZone(id: "zone-\($0)", name: $0.rawValue)
        }

        private static func versionHistory(_ file: Fixture.VersionedFile, now: Date) -> [FileVersion] {
            (0 ..< file.versionCount).map { step in
                let captured = now.addingTimeInterval(-Double(step + 1) * Age.day)
                return FileVersion(
                    id: "\(file)-v\(step)",
                    size: versionSize,
                    modifiedAt: captured,
                    capturedAt: captured,
                    author: FileVersion.Author(label: Person.allCases[step % Person.allCases.count].displayName),
                    label: step == 0 && file == .notes ? Fixture.VersionLabel.approved.rawValue : nil,
                    isPinned: step == 0 && file == .notes
                )
            }
        }

        private static func versionedFiles(
            _ histories: [String: [FileVersion]],
            filter: VersionedFilesFilter
        ) -> [VersionedFile] {
            let query = filter.query.trimmingCharacters(in: .whitespaces).lowercased()
            return Fixture.VersionedFile.allCases.compactMap { file -> VersionedFile? in
                guard let versions = histories["\(file)"], !versions.isEmpty else { return nil }
                return VersionedFile(
                    id: "\(file)",
                    name: file.file.name,
                    relativePath: "\(file.folder)/\(file.file.name)",
                    folder: file.folder,
                    state: file == .roadmap ? .trashed : .live,
                    versions: versions.count,
                    bytes: Int(versionSize) * versions.count,
                    newest: versions.first.map { ServerTimestamp.string(from: $0.capturedAt) },
                    zone: versionedZones.first { $0.name == file.zone.rawValue }
                )
            }
            .filter { file in
                (query.isEmpty || file.relativePath.lowercased().contains(query))
                    && (filter.state.map { $0 == file.state } ?? true)
                    && (filter.zoneID.map { $0 == file.zone?.id } ?? true)
            }
            .sorted { lhs, rhs in
                switch filter.sort {
                case .bytes: lhs.bytes > rhs.bytes
                case .versions: lhs.versions > rhs.versions
                case .newest: (lhs.newest ?? "") > (rhs.newest ?? "")
                case .path: lhs.relativePath.localizedStandardCompare(rhs.relativePath) == .orderedAscending
                }
            }
        }

        private static func installVersionedFileMocks(into client: inout FilesClient, now: Date) {
            let histories = LockIsolated(Dictionary(
                uniqueKeysWithValues: Fixture.VersionedFile.allCases.map { ("\($0)", versionHistory($0, now: now)) }
            ))
            client.fetchVersionedFiles = { _, filter, _, _ in
                let files = versionedFiles(histories.value, filter: filter)
                return VersionedFilesPage(
                    files: files,
                    total: files.count,
                    totalBytes: files.reduce(0) { $0 + $1.bytes },
                    totalVersions: files.reduce(0) { $0 + $1.versions },
                    zones: versionedZones
                )
            }
            client.fetchVersionedFile = { _, id in
                let versions = histories.value[id] ?? []
                return VersionedFileDetail(versions: versions, totalBytes: versionSize * Int64(versions.count))
            }
            client.deleteVersionsOfFile = { _, id, ids in
                histories.withValue { all in
                    let before = all[id]?.count ?? 0
                    all[id] = ids.map { chosen in all[id]?.filter { !chosen.contains($0.id) } ?? [] } ?? []
                    let remaining = all[id]?.count ?? 0
                    return VersionsDeletion(deleted: before - remaining, remaining: remaining)
                }
            }
        }
    }

    private extension LockIsolated where Value == [User] {
        func replace(_ id: String, orThrow notFound: Error, _ change: @Sendable (User) -> User) throws -> User {
            try withValue { list in
                guard let index = list.firstIndex(where: { $0.id == id }) else { throw notFound }
                list[index] = change(list[index])
                return list[index]
            }
        }
    }

    private extension User {
        func rebuilt(
            now: Date,
            username: String? = nil,
            email: String? = nil,
            displayName: String? = nil,
            roles: [String]? = nil,
            clearsLock: Bool = false,
            isTwoFactorEnabled: Bool? = nil
        ) -> User {
            User(
                id: id,
                username: username ?? self.username,
                email: email ?? self.email,
                displayName: displayName ?? self.displayName,
                roles: roles ?? self.roles,
                isEmailVerified: isEmailVerified,
                createdAt: createdAt,
                updatedAt: now,
                authMethods: authMethods,
                lockedUntil: clearsLock ? nil : lockedUntil,
                isTwoFactorEnabled: isTwoFactorEnabled ?? self.isTwoFactorEnabled
            )
        }
    }
#endif
