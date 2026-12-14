import CoreModels
import Localization

extension ShareTarget {
    var createdDetail: String {
        switch self {
        case .anyone: L10n.Shared.noAccountNeeded
        case .users: L10n.CreateShare.summarySpecificPeople
        }
    }

    public var listTitle: String {
        switch self {
        case .anyone: L10n.Shared.publicLink
        case .users: L10n.Shared.people
        }
    }

    func audienceTitle(people: @autoclosure () -> String) -> String {
        switch self {
        case .anyone: L10n.Shared.anyoneWithLink
        case .users: people()
        }
    }

    public func statusAudience(people: @autoclosure () -> String) -> String {
        switch self {
        case .anyone: L10n.Shared.filterAnyone
        case .users: people()
        }
    }
}

public extension ShareAccessMode {
    var shareLabel: String {
        switch self {
        case .readonly: L10n.Shared.viewOnly
        case .readwrite: L10n.Shared.canEdit
        }
    }
}
