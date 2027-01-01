import CoreModels
import Localization

extension LockFeature.Problem {
    func message(account: AccountSummary) -> String {
        switch self {
        case let .signInFailed(error) where error.isUnreachable: L10n.Lock.errorUnreachable(account.serverHost)
        case let .signInFailed(error): LoginFormFeature.message(for: error, on: .credentials)
        case .otherAccount: L10n.Lock.otherAccount(account.displayName)
        case .signOutFailed: L10n.Settings.signOutFailed
        case .switchFailed: L10n.Settings.switchFailed
        }
    }
}
