import CoreModels
import DesignSystem
import SwiftUI

public struct SharePerson: Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// An expiry worth showing on a row: close enough to warn about, or past.
public enum ShareExpiryNotice: Equatable, Sendable {
    case daysLeft(Int)
    case expired
}

/// One share on an item row: who it reaches and how close it is to expiring.
public struct ShareBadge: Equatable, Identifiable, Sendable {
    public let id: Share.ID
    public let isAnyone: Bool
    /// Named recipients (By me) or the sharer (With me).
    public let people: [SharePerson]
    /// Recipients whose name has not resolved yet.
    public let unnamedCount: Int
    public let expiry: ShareExpiryNotice?

    public init(id: Share.ID, isAnyone: Bool, people: [SharePerson], unnamedCount: Int, expiry: ShareExpiryNotice?) {
        self.id = id
        self.isAnyone = isAnyone
        self.people = people
        self.unnamedCount = unnamedCount
        self.expiry = expiry
    }

    public var hasSingleRecipient: Bool {
        !isAnyone && people.count + unnamedCount == 1
    }
}

extension ShareExpiryNotice? {
    public var statusStyle: Typography.TextStyle {
        switch self {
        case .expired: .error
        case .daysLeft, nil: .secondary
        }
    }

    var linkTint: Color {
        switch self {
        case .expired: .negative
        case .daysLeft, nil: .secondaryDS
        }
    }

    var badgeOpacity: Double {
        switch self {
        case .expired: .opacityDim
        case .daysLeft, nil: 1
        }
    }
}
