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

public enum AccountsDisclosure: Equatable, Sendable {
    case collapsed
    case expanded

    var toggled: Self {
        self == .collapsed ? .expanded : .collapsed
    }
}

enum AccountBadge: Equatable {
    case account(AccountSummary)
    case others(Int)
}
