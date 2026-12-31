import AppStorageKeys
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesFeature
import FilesSettings
import FilesSupport
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

extension AppFeature.State {
    mutating func clearSessionExpiry() {
        if sessionDidExpire {
            $sessionDidExpire.withLock { $0 = false }
        }
    }

    mutating func show(_ destination: AppFeature.Destination.State) {
        withAnimation(DSMotion.contentReveal) {
            self.destination = destination
        }
    }
}

extension AppFeature {
    func switchFromAddAccount(to accountID: String, state: inout State) -> Effect<Action> {
        state.addAccount = nil
        if case .locked = state.destination {
            return .send(.destination(.locked(.delegate(.switchAccount(accountID)))))
        }
        return .send(.destination(.authenticated(.mainTab(.delegate(.switchAccount(accountID))))))
    }

    func enterAccountScope(_ accountID: String) {
        cacheScope.set(accountID)
        pendingAccountWipes.remove(accountID)
    }

    func purgeLocalData(_ scratch: SessionScratchStore.Scope) -> @Sendable () -> Void {
        let caches = RebuildableCaches.fromDependencies
        let offlineFileStore = offlineFileStore
        let localDownloadStore = localDownloadStore
        let sessionScratchStore = sessionScratchStore
        return {
            caches.clearAll()
            offlineFileStore.removeAll()
            localDownloadStore.removeAll()
            sessionScratchStore.purge(scratch)
        }
    }

    func beginDownloadScope(
        _ state: inout State,
        accountID: String,
        serverURL: URL,
        userID: String
    ) -> Effect<Action> {
        let scope = DownloadAccountScope.identifier(serverURL: serverURL, userID: userID)
        state.$downloadScope.withLock { $0 = scope }
        let localDownloadStore = localDownloadStore
        return .run { _ in localDownloadStore.recordOwner(accountID, scope) }
    }

    func loadRecordedDownloadScope(_ accountID: String) -> Effect<Action> {
        let localDownloadStore = localDownloadStore
        return .run { send in
            guard let scope = localDownloadStore.ownerScope(accountID) else { return }
            await send(.recordedDownloadScopeLoaded(scope: scope, accountID: accountID))
        }
    }

    var finishAccountWipes: Effect<Action> {
        let accountCacheWipe = accountCacheWipe
        let authClient = authClient
        return .run { _ in await accountCacheWipe.finishPending(authClient: authClient) }
    }

    func stopOfflineWork(leaving accountID: String?) -> Effect<Action> {
        guard let accountID else { return .none }
        return .concatenate(
            .send(.destination(.authenticated(.mainTab(.offline(.accountDeactivated(scope: accountID)))))),
            .send(.destination(.authenticated(.mainTab(.downloadQueue(.accountLeft)))))
        )
    }

    func tearDownExpired(_ state: State, accountID: String) -> Effect<Action> {
        let expired = state.accounts.first { $0.id == accountID }
        let returnAccountID = state.returnAccountID.flatMap { $0 == accountID ? nil : $0 }
        let authClient = authClient
        let accountCacheWipe = accountCacheWipe
        return .run { send in
            accountCacheWipe.markPending(accountID)
            var next: SessionCredentials?
            do {
                next = try await authClient.removeAccount(accountID)
            } catch {
                accountCacheWipe.pendingWipes.remove(accountID)
                await send(.destination(.authenticated(.mainTab(.saveFailed))))
                return
            }
            accountCacheWipe.wipe(accountID)
            if next != nil, let returnAccountID, let back = try? await authClient.switchAccount(returnAccountID) {
                next = back
            }
            await send(.activeAccountTornDown(next, expired: expired))
        }
    }

    func announceExpiredAccounts(_ state: inout State) -> Effect<Action> {
        guard !state.expiredAccounts.isEmpty else { return .none }
        let accounts = state.expiredAccounts
        state.expiredAccounts = []
        return .send(.destination(.authenticated(.mainTab(.accountsSignedOut(accounts)))))
    }

    struct AccountWork: Hashable {
        let accountID: String
    }

    func pruneClientCertificates(keeping serverURL: URL? = nil) -> Effect<Action> {
        let authClient = authClient
        let clientCertificateClient = clientCertificateClient
        let uploadDefaults = uploadDefaults
        let launchFolders = launchFolders
        let shareUploads = shareUploads
        return .run { _ in
            guard let sessions = try? await authClient.listSessionsOrThrow() else { return }
            var keep = Set(sessions.compactMap { ClientCertificateOrigin(url: $0.serverBaseURL) })
            if let serverURL, let origin = ClientCertificateOrigin(url: serverURL) {
                keep.insert(origin)
            }
            await clientCertificateClient.removeAll(keep)
            let signedIn = Set(sessions.map(\.accountID))
            uploadDefaults.retain(signedIn)
            launchFolders.retain(signedIn)
            shareUploads.cancel(signedIn)
        }
    }

    var refreshAccounts: Effect<Action> {
        let authClient = authClient
        return .run { send in
            let sessions = await authClient.listSessions()
            let active = await authClient.activeAccountID()
            await send(.accountsRefreshed(Self.summaries(sessions, activeID: active)))
        }
    }

    func presentAddAccount(_ state: inout State, on serverURL: URL?) -> Effect<Action> {
        guard let serverURL else {
            var login = LoginFormFeature.State()
            login.savedServers = state.accounts.map(\.serverURL)
            state.addAccount = login
            return .none
        }
        var login = LoginFormFeature.State(knownServer: serverURL)
        login.currentPage = .credentials
        state.addAccount = login
        return .send(.addAccount(.presented(.testConnectionButtonTapped)))
    }

    func refuseAddedAccount(_ existing: AccountSummary, returningTo activeID: String?) -> Effect<Action> {
        let authClient = authClient
        return .concatenate(
            .run { send in
                var isRestored = true
                if let activeID, activeID != existing.id {
                    do {
                        _ = try await authClient.switchAccount(activeID)
                    } catch {
                        isRestored = false
                    }
                }
                await send(.addAccount(.presented(.accountAlreadyAdded(existing))))
                if !isRestored {
                    await send(.destination(.authenticated(.mainTab(.saveFailed))))
                }
            },
            refreshAccounts
        )
    }

    func storeProfile(_ credentials: SessionCredentials, of user: User) -> Effect<Action> {
        guard credentials.displayName != user.displayName || credentials.isAdmin != user.isAdmin
            || credentials.userID != user.id
        else { return .none }
        let authClient = authClient
        return .run { _ in
            try? await authClient.setProfile(credentials.accountID, user)
        }
    }

    static func summaries(_ sessions: [SessionCredentials], activeID: String?) -> [AccountSummary] {
        sessions.map { AccountSummary($0, isActive: $0.accountID == activeID) }
    }

    func teardownToLogin(
        _ state: inout State,
        removesClientCertificates: Bool,
        endedSession: AccountSummary? = nil
    ) -> Effect<Action> {
        state.expiredAccounts = []
        state.returnAccountID = nil
        state.clearAccountSharedState()
        state.$downloadScope.withLock { $0 = "" }
        cacheScope.set("")
        cacheScope.markEveryAccountWiped()
        state.didAuthenticateFromLogin = false
        state.addAccount = nil
        state.pendingAddedAccount = nil
        state.show(.unauthenticated(endedSession.map(LoginFormFeature.State.init(endedSessionOf:)) ?? .init()))
        return wipeEverything(removesClientCertificates: removesClientCertificates)
    }

    func wipeEverything(removesClientCertificates: Bool) -> Effect<Action> {
        let authClient = authClient
        let purge = purgeLocalData(.everything)
        let pendingAccountWipes = pendingAccountWipes
        let clientCertificateClient = clientCertificateClient
        let uploadDefaults = uploadDefaults
        let launchFolders = launchFolders
        let shareUploads = shareUploads
        let wipe: Effect<Action> = .run { _ in
            await authClient.clearAllSessions()
            purge()
            for accountID in pendingAccountWipes.accounts() {
                pendingAccountWipes.remove(accountID)
            }
            if removesClientCertificates {
                await clientCertificateClient.removeAll([])
                uploadDefaults.retain([])
                launchFolders.retain([])
                shareUploads.cancel([])
            }
        }
        return .merge(
            .run { @MainActor _ in
                @Dependency(\.defaultAppStorage) var defaultAppStorage
                AppStorageKeys.resetSessionPreferences(in: defaultAppStorage)
            },
            .concatenate(wipe, refreshAccounts)
        )
    }
}
