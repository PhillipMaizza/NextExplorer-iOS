import AppStorageKeys
import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesFeature
import FilesSupport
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
            state.show(.unauthenticated(.init()))
            return refreshAccounts
        }
        if credentials.isLocked {
            let account = AccountSummary(credentials, isActive: true)
            state.show(.locked(LockFeature.State(account: account)))
            return refreshAccounts
        }

        enterAccountScope(credentials.accountID)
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
        guard credentials.belongs(to: user) else {
            return tearDownExpired(state, accountID: credentials.accountID)
        }
        let user = user.named(credentials.username)
        state.clearSessionExpiry()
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
            var settingsUser = Effect<Action>.none
            if current.user != user {
                current.user = user
                state.destination = .authenticated(current)
                settingsUser = .send(.destination(.authenticated(.mainTab(.userChanged(user)))))
            }
            return .merge(settingsUser, accounts, recordOwner, announceExpiredAccounts(&state))
        }
        state.show(authenticatedDestination(
            serverURL: credentials.serverBaseURL,
            user: user,
            accountID: credentials.accountID
        ))
        return .merge(accounts, recordOwner, announceExpiredAccounts(&state))
    }

    func activate(_ state: inout State, credentials: SessionCredentials) -> Effect<Action> {
        let leavingAccountID = state.currentAccountID
        if state.returnAccountID == nil {
            state.returnAccountID = leavingAccountID
        }
        if credentials.isLocked || state.unsavedLocks.contains(credentials.accountID) {
            return .concatenate(
                stopOfflineWork(leaving: leavingAccountID),
                .send(.lockShown(AccountSummary(credentials.locked, isActive: true))),
                refreshAccounts
            )
        }
        state.clearAccountSharedState()
        state.clearSessionExpiry()
        enterAccountScope(credentials.accountID)
        thumbnailCache.clearMemory()
        state.$downloadScope.withLock { $0 = "" }
        state.didAuthenticateFromLogin = false
        state.show(authenticatedDestination(
            serverURL: credentials.serverBaseURL,
            user: User(id: "", username: credentials.username ?? "", email: nil),
            accountID: credentials.accountID
        ))
        return .merge(
            stopOfflineWork(leaving: leavingAccountID),
            .concatenate(loadRecordedDownloadScope(credentials.accountID), refreshAccounts),
            finishAccountWipes,
            validateSession(credentials)
        )
    }

    func signedInFromLogin(_ state: inout State, user: User, serverURL: URL) -> Effect<Action> {
        state.clearSessionExpiry()
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        enterAccountScope(accountID)
        let recordOwner = beginDownloadScope(
            &state,
            accountID: accountID,
            serverURL: serverURL,
            userID: user.id
        )
        state.didAuthenticateFromLogin = true
        state.destination = authenticatedDestination(serverURL: serverURL, user: user, accountID: accountID)
        let purge = purgeLocalData(.keepingActiveTransfers)
        let accountCacheWipe = accountCacheWipe
        let authClient = authClient
        return .merge(
            refreshAccounts,
            .run { send in
                let sessions = try? await authClient.listSessionsOrThrow()
                let others = sessions?.filter { $0.accountID != accountID }
                if others?.isEmpty == true {
                    purge()
                    return
                }
                await accountCacheWipe.finishPending(authClient: authClient)
                let unlockedIDs = Self.unlockedIDs(in: others ?? [])
                if !unlockedIDs.isEmpty {
                    await send(.lockFailed(unlockedIDs))
                }
            }
            .concatenate(with: recordOwner),
            pruneClientCertificates(keeping: serverURL)
        )
    }

    func activateAddedAccount(_ state: State) -> Effect<Action> {
        guard let added = state.pendingAddedAccount else { return refreshAccounts }
        let accountID = SessionCredentials.accountID(serverURL: added.serverURL, username: added.user.username)
        let authClient = authClient
        return .run { send in
            let activated = try? await authClient.switchAccount(accountID)
            await send(.addedAccountOpened(didSucceed: activated != nil))
        }
    }

    func keepCurrentAccount(_ state: inout State) -> Effect<Action> {
        state.pendingAddedAccount = nil
        return .merge(refreshAccounts, .send(.destination(.authenticated(.mainTab(.saveFailed)))))
    }

    func adoptAddedAccount(_ state: inout State) -> Effect<Action> {
        guard let added = state.pendingAddedAccount else { return .none }
        state.pendingAddedAccount = nil
        let user = added.user
        let serverURL = added.serverURL
        state.clearAccountSharedState()
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        let leavingAccountID = state.currentAccountID
        enterAccountScope(accountID)
        thumbnailCache.clearMemory()
        let recordOwner = beginDownloadScope(
            &state,
            accountID: accountID,
            serverURL: serverURL,
            userID: user.id
        )
        state.didAuthenticateFromLogin = false
        state.show(authenticatedDestination(serverURL: serverURL, user: user, accountID: accountID))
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
