import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

extension SharedFeature.Segment {
    var emptyMessage: String {
        switch self {
        case .byMe: L10n.Shared.emptyByMe
        case .withMe: L10n.Shared.emptyWithMe
        }
    }

    var peopleTitle: String {
        switch self {
        case .byMe: L10n.Shared.metaSharedWith
        case .withMe: L10n.Shared.metaSharedBy
        }
    }

    var dateLabel: String {
        switch self {
        case .byMe: L10n.Shared.metaShared
        case .withMe: L10n.Shared.metaReceived
        }
    }

    var guide: ListGuide {
        switch self {
        case .byMe: .sharedByMe
        case .withMe: .sharedWithMe
        }
    }
}

extension SharedFeature.ExpiryNotice? {
    var statusStyle: Typography.TextStyle {
        self == .expired ? .error : .secondary
    }

    var linkTint: Color {
        self == .expired ? .negative : .secondaryDS
    }

    var badgeOpacity: Double {
        self == .expired ? .opacityDim : 1
    }
}

extension SharedFeature.FilterOption {
    var title: String {
        switch filter {
        case .all: L10n.Shared.filterAll
        case .anyone: L10n.Shared.filterAnyone
        case .people: name
        }
    }
}

extension SharedFeature.ExpiryNotice {
    var cellText: String {
        switch self {
        case .expired: L10n.Shared.metaExpired
        case let .daysLeft(days): L10n.Shared.daysLeft(days)
        }
    }

    var badgeText: String {
        switch self {
        case .expired: L10n.Shared.badgeExpired
        case let .daysLeft(days): L10n.Shared.daysLeft(days)
        }
    }
}

extension SharedFeature.State {
    func isDeleting(_ share: Share) -> Bool {
        deletingIDs.contains(share.id)
    }
}
