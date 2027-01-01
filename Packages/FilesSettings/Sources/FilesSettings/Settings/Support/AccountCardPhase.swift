import CoreModels
import Foundation

public enum AccountCardPhase: Equatable, Sendable {
    case hidden
    case addAccount
    case chosen(URL?)

    var isShown: Bool {
        self == .addAccount
    }
}

enum AccountBadge: Equatable {
    case account(AccountSummary)
    case others(Int)
}
