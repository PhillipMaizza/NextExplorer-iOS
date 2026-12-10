import CoreModels
import Dependencies
import Foundation
import Keychain
import NetworkClient

public extension AuthClient {
    static func live(
        networkClient: NetworkClient,
        keychainClient: KeychainClient,
        cookieStorage: HTTPCookieStorage
    ) -> AuthClient {
        let localAuthService = LocalAuthService(networkClient: networkClient)
        let auth = LiveAuth(
            localAuthService: localAuthService,
            cookieStore: SessionCookieStore(keychainClient: keychainClient, cookieStorage: cookieStorage)
        )
        return AuthClient(
            fetchStatus: { serverURL in
                try await localAuthService.status(serverURL: serverURL)
            },
            fetchBranding: { serverURL in
                try await localAuthService.branding(serverURL: serverURL)
            },
            login: auth.login,
            loginTOTP: auth.loginTOTP,
            loginOIDC: auth.loginOIDC,
            me: { serverURL in
                try await localAuthService.me(serverURL: serverURL)
            },
            logout: { serverURL in
                try? await localAuthService.logout(serverURL: serverURL)
            },
            restoreSession: auth.restoreSession,
            loadSession: auth.loadSession,
            listSessions: auth.listSessions,
            listSessionsOrThrow: auth.listSessionsOrThrow,
            activeAccountID: auth.activeAccountID,
            switchAccount: auth.switchAccount,
            removeAccount: auth.removeAccount,
            clearActiveSession: auth.clearActiveSession,
            clearAllSessions: auth.clearAllSessions,
            lockSessions: auth.lockSessions,
            endSession: { credentials in
                try? await localAuthService.logout(serverURL: credentials.serverBaseURL, credentials: credentials)
            },
            setRequireSignIn: auth.setRequireSignIn,
            setProfile: auth.setProfile
        )
    }
}

/// The launch keychain migrations as separate steps, with the gate that holds keychain reads
/// back while they run, for a caller that runs them off the main thread.
public enum KeychainMigration {
    /// Reads wait from now until `finish()`.
    public static func begin() {
        KeychainMigrationGate.shared.begin()
    }

    public static func finish() {
        KeychainMigrationGate.shared.finish()
    }

    public static func sharedGroup() {
        KeychainClient.migrateToSharedGroupIfNeeded()
    }

    public static func legacyMac() {
        KeychainClient.migrateLegacyMacItemsIfNeeded()
    }
}

extension AuthClient: DependencyKey {
    public static var liveValue: AuthClient {
        @Dependency(\.networkClient) var networkClient
        @Dependency(\.keychainClient) var keychainClient
        @Dependency(\.cookieStorage) var cookieStorage
        return .live(networkClient: networkClient, keychainClient: keychainClient, cookieStorage: cookieStorage)
    }
}

public extension DependencyValues {
    var authClient: AuthClient {
        get { self[AuthClient.self] }
        set { self[AuthClient.self] = newValue }
    }
}
