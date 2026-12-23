import AuthClient
import ComposableArchitecture
import CoreModels
import FilesClient
import FilesFeature
import FilesSettings
import Foundation

@Reducer
public struct AuthenticatedFeature {
    @ObservableState
    public struct State: Equatable {
        var serverURL: URL
        var user: User
        public var mainTab: MainTabFeature.State

        init(serverURL: URL, user: User, launchFolder: String? = nil) {
            self.serverURL = serverURL
            self.user = user
            mainTab = MainTabFeature.State(serverURL: serverURL, user: user, launchFolder: launchFolder)
        }

        /// This account's stable identity, matching `SessionCredentials.accountID`.
        var accountID: String {
            SessionCredentials.accountID(serverURL: serverURL, username: user.username)
        }
    }

    public enum Action: Sendable {
        case mainTab(MainTabFeature.Action)
        /// The active account changed as a result of a switch / sign out / removal performed here;
        /// carries the account now active (`nil` when none remain).
        case accountChangeResolved(SessionCredentials?)
        /// The stored accounts could not be read, so nothing was switched or removed and the user
        /// is told.
        case accountChangeFailed
        case delegate(Delegate)

        @CasePathable
        public enum Delegate: Equatable, Sendable {
            /// The active account changed (or, with `nil`, the last account was signed out).
            /// `AppFeature` remounts the authenticated UI or drops to login.
            case activeAccountChanged(SessionCredentials?)
            /// The user asked to add another server; `AppFeature` presents the login sheet.
            case addAccountRequested(on: URL?)
        }
    }

    @Dependency(\.authClient) var authClient
    @Dependency(\.continuousClock) var clock

    private var accountCacheWipe: AccountCacheWipe {
        .fromDependencies
    }

    private enum Constants {
        /// How long the sign out confirmation takes to slide away, so the login screen is not
        /// revealed underneath it.
        static let promptDismissDuration: Duration = .seconds(0.4)
    }

    init() {}

    /// Signs `accountID` out and wipes its caches. It is listed as pending before its session goes,
    /// so a kill in between cannot orphan its files; an unreadable keychain removes nothing.
    private func remove(_ accountID: String) -> Effect<Action> {
        let authClient = authClient
        let accountCacheWipe = accountCacheWipe
        return .run { send in
            do {
                let next = try await accountCacheWipe.signOut(accountID, authClient: authClient)
                await send(.accountChangeResolved(next))
            } catch {
                await send(.accountChangeFailed)
            }
        }
    }

    public var body: some ReducerOf<Self> {
        Scope(state: \.mainTab, action: \.mainTab) {
            MainTabFeature()
        }
        Reduce { state, action in
            switch action {
            case .mainTab(.delegate(.signOutButtonTapped)):
                // The top "Sign Out" signs the ACTIVE account out and hands off to the next
                // remaining account, if any. This account's cached data is removed here; the full
                // teardown (every store, preferences) is done by `AppFeature` once the delegate
                // below reports no account is left.
                return .merge(.send(.mainTab(.settings(.account(.signOutStarted)))), remove(state.accountID))

            case let .mainTab(.delegate(.switchAccount(accountID))):
                let authClient = authClient
                return .merge(.send(.mainTab(.settings(.account(.switchStarted)))), .run { send in
                    // An unknown account switches nothing: it does not mean the last account is
                    // gone, which is what `nil` tells `accountChangeResolved`.
                    let switched: SessionCredentials?
                    do {
                        switched = try await authClient.switchAccount(accountID)
                    } catch {
                        await send(.accountChangeFailed)
                        return
                    }
                    guard let switched else {
                        await send(.mainTab(.settings(.account(.failureCleared))))
                        return
                    }
                    await send(.accountChangeResolved(switched))
                })

            case let .mainTab(.delegate(.removeAccount(accountID))):
                return .merge(.send(.mainTab(.settings(.account(.failureCleared)))), remove(accountID))

            case .accountChangeFailed:
                return .send(.mainTab(.settings(.account(.changeFailed))))

            case let .mainTab(.delegate(.addAccountRequested(serverURL))):
                return .send(.delegate(.addAccountRequested(on: serverURL)))

            case let .accountChangeResolved(credentials):
                guard credentials == nil else {
                    return .merge(
                        .send(.mainTab(.settings(.account(.changeResolved)))),
                        .send(.delegate(.activeAccountChanged(credentials)))
                    )
                }
                // The last account is gone and `AppFeature` is about to swap in the login screen.
                // Close the confirmation first and let it finish sliding away: swapping at once
                // leaves it hanging over the login screen until UIKit gets round to dismissing it.
                let clock = clock
                return .merge(
                    .send(.mainTab(.settings(.account(.lastAccountLeft)))),
                    .run { send in
                        try await clock.sleep(for: Constants.promptDismissDuration)
                        await send(.delegate(.activeAccountChanged(nil)))
                    }
                )

            case .mainTab, .delegate:
                return .none
            }
        }
    }
}
