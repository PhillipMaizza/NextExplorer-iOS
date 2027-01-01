import CoreModels
import Foundation
import SampleData

extension SettingsFeature.State {
    public static var preview: Self {
        Self(
            serverURL: SampleServer.url,
            user: User.previewAdmin
        )
    }

    static func previewAccounts(count: Int, isExpanded: Bool = false) -> Self {
        var state = preview
        let usernames = [SampleName.janeDoe, "Sam Rivers", "Alex Kim"]
        state.$accounts.withLock {
            $0 = (0 ..< count).map { index in
                AccountSummary(
                    id: "preview-\(index)",
                    username: usernames[index % usernames.count],
                    serverURL: state.serverURL,
                    isActive: index == 0,
                    isAdmin: index == 0
                )
            }
        }
        state.account.disclosure = isExpanded ? .expanded : .collapsed
        return state
    }

    static var previewRequiringSignIn: Self {
        let state = preview
        state.$accounts.withLock {
            $0 = [
                AccountSummary(
                    id: SessionCredentials.accountID(serverURL: state.serverURL, username: state.user.username),
                    username: state.user.username,
                    serverURL: state.serverURL,
                    isActive: true,
                    requireSignIn: RequireSignIn()
                ),
            ]
        }
        return state
    }
}
