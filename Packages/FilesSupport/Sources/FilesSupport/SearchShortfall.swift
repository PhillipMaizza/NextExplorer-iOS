import CoreModels
import FilesClient
import Localization

/// The two ways a search answer can be short of the whole truth, as the web client says them.
public enum SearchShortfall: Equatable, Sendable {
    /// The search hit its time budget: these are the results found so far.
    case stoppedEarly
    /// The page is full; there may be more past the first `count`.
    case firstOnly(count: Int)

    public init?(_ page: SearchPage) {
        if page.isTruncated {
            self = .stoppedEarly
        } else if page.isComplete {
            return nil
        } else {
            self = .firstOnly(count: page.limit ?? page.items.count)
        }
    }
}

public extension SearchShortfall {
    var message: String {
        switch self {
        case .stoppedEarly: L10n.Browse.searchStoppedEarly
        case let .firstOnly(count): L10n.Browse.searchFirstOnly(count)
        }
    }
}

public extension SearchShortfall? {
    func widerLimit(than limit: Int) -> Int? {
        guard case .firstOnly = self else { return nil }
        return FilesClient.searchLimitSteps.first { $0 > limit }
    }
}
