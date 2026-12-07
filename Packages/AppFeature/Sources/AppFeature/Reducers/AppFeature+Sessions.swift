import AppStorageKeys
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesFeature
import Foundation
import NetworkClient
import ShareUploads
import SwiftUI

extension AppFeature {
    func restoreSession(
        _ state: inout State,
        credentials: SessionCredentials?,
        recordedScope: String?
    ) -> Effect<Action> {
        guard let credentials else {
            withAnimation(DSMotion.contentReveal) {
                state.destination = .unauthenticated(.init())
            }
            return refreshAccounts
        }
        if credentials.isLocked {
            let account = AccountSummary(credentials, isActive: true)
            withAnimation(DSMotion.contentReveal) {
                state.destination = .locked(LockFeature.State(account: account))
            }
            return refreshAccounts
        }

        CacheAccountScope.set(credentials.accountID)
        pendingAccountWipes.remove(credentials.accountID)
        if let recordedScope {
            state.$downloadScope.withLock { $0 = recordedScope }
        }

        if case .authenticated = state.destination {} else {
            state.destination = authenticatedDestination(
                serverURL: credentials.serverBaseURL,
                user: User(id: "", username: credentials.username ?? "", email: nil),
                accountID: credentials.accountID
            )
        }
        return .merge(
            refreshAccounts,
            finishAccountWipes,
            validateSession(credentials)
        )
    }

    func validated(_ state: inout State, user: User, credentials: SessionCredentials) -> Effect<Action> {
        guard credentials.accountID == state.currentAccountID else { return .none }
        guard credentials.username == nil || credentials.username == user.username else {
            return tearDownExpired(state, accountID: credentials.accountID)
        }
        if state.sessionDidExpire {
            state.$sessionDidExpire.withLock { $0 = false }
        }
        state.returnAccountID = nil
        let recordOwner = beginDownloadScope(
            &state,
            accountID: credentials.accountID,
            serverURL: credentials.serverBaseURL,
            userID: user.id
        )
        let accounts = Effect<Action>.concatenate(
            storeProfile(credentials, of: user),
            refreshAccounts
        )
        if case var .authenticated(current) = state.destination,
           current.accountID == credentials.accountID
        {
            if current.user != user {
                current.user = user
                current.mainTab.settings.user = user
                current.mainTab.browse.root.$isAdmin.withLock { $0 = user.isAdmin }
                state.destination = .authenticated(current)
            }
            return .merge(accounts, recordOwner, announceExpiredAccounts(&state))
        }
        withAnimation(DSMotion.contentReveal) {
            state.destination = authenticatedDestination(
                serverURL: credentials.serverBaseURL,
                user: user,
                accountID: credentials.accountID
            )
        }
        return .merge(accounts, recordOwner, announceExpiredAccounts(&state))
    }

    func activate(_ state: inout State, credentials: SessionCredentials) -> Effect<Action> {
        let leavingAccountID = state.currentAccountID
        if state.returnAccountID == nil {
            state.returnAccountID = leavingAccountID
        }
        if credentials.isLocked {
            return .concatenate(
                stopOfflineWork(leaving: leavingAccountID),
                .send(.lockShown(AccountSummary(credentials, isActive: true))),
                refreshAccounts
            )
        }
        state.clearAccountSharedState()
        if state.sessionDidExpire {
            state.$sessionDidExpire.withLock { $0 = false }
        }
        CacheAccountScope.set(credentials.accountID)
        pendingAccountWipes.remove(credentials.accountID)
        thumbnailCache.clearMemory()
        state.$downloadScope.withLock { $0 = "" }
        state.didAuthenticateFromLogin = false
        withAnimation(DSMotion.contentReveal) {
            state.destination = authenticatedDestination(
                serverURL: credentials.serverBaseURL,
                user: User(id: "", username: credentials.username ?? "", email: nil),
                accountID: credentials.accountID
            )
        }
        return .merge(
            stopOfflineWork(leaving: leavingAccountID),
            .concatenate(loadRecordedDownloadScope(credentials.accountID), refreshAccounts),
            finishAccountWipes,
            validateSession(credentials)
        )
    }

    func signedInFromLogin(_ state: inout State, user: User, serverURL: URL) -> Effect<Action> {
        if state.sessionDidExpire {
            state.$sessionDidExpire.withLock { $0 = false }
        }
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        CacheAccountScope.set(accountID)
        pendingAccountWipes.remove(accountID)
        let recordOwner = beginDownloadScope(
            &state,
            accountID: accountID,
            serverURL: serverURL,
            userID: user.id
        )
        state.didAuthenticateFromLogin = true
        state.destination = authenticatedDestination(serverURL: serverURL, user: user, accountID: accountID)
        let caches = RebuildableCaches.fromDependencies
        let offlineFileStore = offlineFileStore
        let localDownloadStore = localDownloadStore
        let sessionScratchStore = sessionScratchStore
        return .merge(
            refreshAccounts,
            .run { _ in
                caches.clearAll()
                offlineFileStore.removeAll()
                localDownloadStore.removeAll()
                sessionScratchStore.purge(.keepingActiveTransfers)
            }
            .concatenate(with: recordOwner),
            pruneClientCertificates(keeping: serverURL)
        )
    }

    func adoptAddedAccount(_ state: inout State) -> Effect<Action> {
        guard let added = state.pendingAddedAccount else { return .none }
        state.pendingAddedAccount = nil
        let user = added.user
        let serverURL = added.serverURL
        state.clearAccountSharedState()
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        let leavingAccountID = state.currentAccountID
        CacheAccountScope.set(accountID)
        pendingAccountWipes.remove(accountID)
        thumbnailCache.clearMemory()
        let recordOwner = beginDownloadScope(
            &state,
            accountID: accountID,
            serverURL: serverURL,
            userID: user.id
        )
        state.didAuthenticateFromLogin = false
        withAnimation(DSMotion.contentReveal) {
            state.destination = authenticatedDestination(serverURL: serverURL, user: user, accountID: accountID)
        }
        return .merge(
            stopOfflineWork(leaving: leavingAccountID),
            refreshAccounts,
            recordOwner,
            finishAccountWipes,
            pruneClientCertificates(keeping: serverURL)
        )
    }

    func authenticatedDestination(serverURL: URL, user: User, accountID: String) -> Destination.State {
        .authenticated(
            AuthenticatedFeature.State(serverURL: serverURL, user: user, launchFolder: launchFolders.load(accountID))
        )
    }

    func validateSession(_ credentials: SessionCredentials) -> Effect<Action> {
        let authClient = authClient
        return .run { send in
            do {
                let user = try await authClient.me(credentials.serverBaseURL)
                await send(.sessionValidationResponse(.success(user), credentials))
            } catch {
                let authError = (error as? AuthClientError) ?? .network(String(describing: error))
                await send(.sessionValidationResponse(.failure(authError), credentials))
            }
        }
    }
}
