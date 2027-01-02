import AuthClient
import AuthFeature
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Foundation
import SwiftUI

extension AppFeature {
    func reduceLock(into state: inout State, action: Action) -> Effect<Action> {
        switch action {
        case .appLeft:
            guard state.accounts.contains(where: { !$0.isLocked && $0.requireSignIn != nil }) else { return .none }
            state.leftAt = date.now
            return lockDue(&state, away: .zero)
        case .appReturned:
            guard let leftAt = state.leftAt else { return .none }
            state.leftAt = nil
            return lockDue(&state, away: .seconds(abs(date.now.timeIntervalSince(leftAt))))
        case let .lockShown(account):
            showLock(&state, account: account)
            return .none
        case let .accountsLocked(locked):
            state.unsavedLocks?.subtract(locked.map(\.accountID))
            return finishLocking(locked)
        case let .lockFailed(accountIDs):
            state.keepUnsavedLocks(accountIDs)
            return .none
        case let .destination(.locked(.delegate(.signedIn(user, serverURL)))):
            return lockSignedIn(&state, user: user, serverURL: serverURL)
        case .destination(.locked(.delegate(.signOutRequested))):
            return signOutLocked(state)
        case let .destination(.locked(.delegate(.switchAccount(accountID)))):
            return switchFromLock(to: accountID)
        case let .destination(.locked(.delegate(.addAccountRequested(serverURL)))):
            return presentAddAccount(&state, on: serverURL)
        case let .lockedAccountSignedOut(next):
            guard let next else {
                return teardownToLogin(&state, removesClientCertificates: true)
            }
            return .merge(.send(.activateAccount(next)), pruneClientCertificates())
        default:
            return .none
        }
    }

    var lockAndRestore: Effect<Action> {
        let authClient = authClient
        let localDownloadStore = localDownloadStore
        let accountCacheWipe = accountCacheWipe
        return .run { send in
            let locked = try? await authClient.lockSessions { $0.requireSignIn != nil }
            let credentials = await authClient.restoreSession().map { restored in
                restored.requireSignIn == nil ? restored : restored.locked
            }
            let scope = credentials.flatMap { localDownloadStore.ownerScope($0.accountID) }
            await send(.sessionRestoreResponse(credentials, recordedDownloadScope: scope))
            guard let locked else {
                let sessions = try? await authClient.listSessionsOrThrow()
                await send(.lockFailed(sessions.map(Self.unlockedIDs)))
                return
            }
            await Self.endLockedSessions(locked, authClient: authClient, accountCacheWipe: accountCacheWipe)
        }
    }

    static func unlockedIDs(in sessions: [SessionCredentials]) -> Set<String> {
        Set(sessions.filter { $0.requireSignIn != nil && !$0.isLocked }.map(\.accountID))
    }

    private func lockDue(_ state: inout State, away: Duration) -> Effect<Action> {
        let timedOut = state.accounts.filter { $0.requireSignIn?.lockAfter.locks(after: away) == true }.map(\.id)
        let due = (state.unsavedLocks ?? []).union(timedOut)
            .intersection(state.accounts.filter { !$0.isLocked }.map(\.id))
        guard !due.isEmpty else { return .none }
        let authClient = authClient
        let lockDue = Effect<Action>.run { send in
            do {
                try await send(.accountsLocked(authClient.lockSessions { due.contains($0.accountID) }))
            } catch {
                await send(.lockFailed(due))
            }
        }
        guard var account = state.accounts.first(where: { $0.id == state.currentAccountID && due.contains($0.id) })
        else {
            return lockDue
        }
        account.isLocked = true
        return .concatenate(
            stopOfflineWork(leaving: account.id),
            .send(.lockShown(account)),
            lockDue
        )
    }

    private func switchFromLock(to accountID: String) -> Effect<Action> {
        let authClient = authClient
        return .run { send in
            do {
                guard let credentials = try await authClient.switchAccount(accountID) else {
                    await send(.destination(.locked(.switchFailed)))
                    return
                }
                await send(.activateAccount(credentials))
            } catch {
                await send(.destination(.locked(.switchFailed)))
            }
        }
    }

    private func showLock(_ state: inout State, account: AccountSummary) {
        state.clearAccountSharedState()
        state.$downloadScope.withLock { $0 = "" }
        state.addAccount = nil
        state.pendingAddedAccount = nil
        state.didAuthenticateFromLogin = false
        thumbnailCache.clearMemory()
        state.show(.locked(LockFeature.State(account: account)))
    }

    private func finishLocking(_ locked: [SessionCredentials]) -> Effect<Action> {
        let accountCacheWipe = accountCacheWipe
        let authClient = authClient
        return .merge(
            refreshAccounts,
            .run { _ in
                await Self.endLockedSessions(locked, authClient: authClient, accountCacheWipe: accountCacheWipe)
            }
        )
    }

    static func endLockedSessions(
        _ locked: [SessionCredentials],
        authClient: AuthClient,
        accountCacheWipe: AccountCacheWipe
    ) async {
        for credentials in locked where credentials.requireSignIn?.shouldKeepOfflineFiles == false {
            accountCacheWipe.wipeLocked(credentials.accountID)
        }
        await withTaskGroup { group in
            for credentials in locked {
                group.addTask { await authClient.endSession(credentials) }
            }
        }
    }

    private func lockSignedIn(_ state: inout State, user: User, serverURL: URL) -> Effect<Action> {
        guard case let .locked(lock) = state.destination else { return .none }
        let accountID = SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        guard accountID == lock.account.id else {
            return refuseOtherAccount(
                accountID,
                lockedID: lock.account.id,
                knownIDs: Set(state.accounts.map(\.id))
            )
        }
        return unlock(
            &state,
            user: user,
            serverURL: serverURL,
            accountID: accountID,
            isFlooded: lock.signIn != nil
        )
    }

    private func signOutLocked(_ state: State) -> Effect<Action> {
        guard case let .locked(lock) = state.destination else { return .none }
        let accountCacheWipe = accountCacheWipe
        let authClient = authClient
        let accountID = lock.account.id
        return .run { send in
            do {
                let next = try await accountCacheWipe.signOut(accountID, authClient: authClient)
                await send(.lockedAccountSignedOut(next))
            } catch {
                await send(.destination(.locked(.signOutFailed)))
            }
        }
    }

    private func unlock(
        _ state: inout State,
        user: User,
        serverURL: URL,
        accountID: String,
        isFlooded: Bool
    ) -> Effect<Action> {
        state.clearSessionExpiry()
        enterAccountScope(accountID)
        let recordOwner = beginDownloadScope(
            &state,
            accountID: accountID,
            serverURL: serverURL,
            userID: user.id
        )
        let unlocked = authenticatedDestination(serverURL: serverURL, user: user, accountID: accountID)
        if isFlooded {
            state.didAuthenticateFromLogin = true
            state.destination = unlocked
        } else {
            state.show(unlocked)
        }
        return .merge(refreshAccounts, recordOwner, finishAccountWipes)
    }

    private func refuseOtherAccount(
        _ accountID: String,
        lockedID: String,
        knownIDs: Set<String>
    ) -> Effect<Action> {
        let authClient = authClient
        return .concatenate(
            .run { send in
                var isRestored = true
                do {
                    if !knownIDs.contains(accountID) {
                        _ = try await authClient.removeAccount(accountID)
                    }
                    _ = try await authClient.switchAccount(lockedID)
                } catch {
                    isRestored = false
                }
                await send(.destination(.locked(.otherAccountRefused)))
                if !isRestored {
                    await send(.destination(.locked(.switchFailed)))
                }
            },
            refreshAccounts
        )
    }
}

extension AppFeature.Destination.State {
    func accepts(_ action: AppFeature.Destination.Action) -> Bool {
        switch action {
        case .unauthenticated: self.is(\.unauthenticated)
        case .authenticated: self.is(\.authenticated)
        case .locked: self.is(\.locked)
        }
    }
}

extension AppFeature.State {
    mutating func keepUnsavedLocks(_ accountIDs: Set<String>?) {
        let listed = accounts.filter { $0.requireSignIn != nil && !$0.isLocked }.map(\.id)
        guard let unsaved = accountIDs ?? (accounts.isEmpty ? nil : Set(listed)) else {
            unsavedLocks = nil
            return
        }
        unsavedLocks = (unsavedLocks ?? []).union(unsaved.filter { $0 != currentAccountID })
    }

    func isLockUnsaved(_ credentials: SessionCredentials) -> Bool {
        unsavedLocks?.contains(credentials.accountID) ?? (credentials.requireSignIn != nil)
    }
}
