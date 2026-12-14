import CoreModels
import Foundation

public enum AccountCardPhase: Equatable, Sendable {
    case hidden
    case switcher
    case addAccount
    case picked(Pick)

    public enum Pick: Equatable, Sendable {
        case account(AccountSummary.ID)
        case server(URL?)
        case remove(AccountSummary)
        case signOut
    }

    var isShown: Bool {
        self == .switcher || self == .addAccount
    }
}
