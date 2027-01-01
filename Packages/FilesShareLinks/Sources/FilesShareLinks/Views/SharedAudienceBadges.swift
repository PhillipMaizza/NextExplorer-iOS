import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let avatarSize: CGFloat = 28
    static let avatarOverlap: CGFloat = -.size4
    static let avatarRing: CGFloat = .size2
    static let maxAvatars = 2
    static let globeSize: CGFloat = .iconXSmall
}

/// Who an item's shares reach: its public link as a globe circle, live first, then each people
/// share as its own avatar stack.
public struct SharedAudienceBadgeRow: View {
    let badges: [ShareBadge]
    var ringColor = Color.backgroundSecondary
    var linkFill = Color.backgroundPrimary

    private var linkBadge: ShareBadge? {
        let links = badges.filter(\.isAnyone)
        return links.first { $0.expiry != .expired } ?? links.first
    }

    public init(badges: [ShareBadge], ringColor: Color = .backgroundSecondary, linkFill: Color = .backgroundPrimary) {
        self.badges = badges
        self.ringColor = ringColor
        self.linkFill = linkFill
    }

    public var body: some View {
        HStack(spacing: .space4) {
            if let linkBadge {
                SharedLinkCircle(expiry: linkBadge.expiry, fill: linkFill)
            }
            ForEach(badges.filter { !$0.isAnyone }) { SharedPeopleStack(badge: $0, ringColor: ringColor) }
        }
        .fixedSize()
    }
}

private struct SharedLinkCircle: View {
    let expiry: ShareExpiryNotice?
    let fill: Color

    var body: some View {
        IconKit.web
            .resizable().scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(expiry.linkTint)
            .frame(width: Constants.globeSize, height: Constants.globeSize)
            .frame(width: Constants.avatarSize, height: Constants.avatarSize)
            .background(Circle().fill(fill))
            .opacity(expiry.badgeOpacity)
            .accessibilityLabel(L10n.Shared.anyoneWithLink)
    }
}

struct SharedPeopleStack: View {
    let badge: ShareBadge
    /// The surface behind the row, drawn as a ring so overlapping avatars read apart.
    var ringColor = Color.backgroundSecondary

    private var shownPeople: ArraySlice<SharePerson> {
        badge.people.prefix(Constants.maxAvatars)
    }

    private var hiddenCount: Int {
        badge.people.count - shownPeople.count + badge.unnamedCount
    }

    var body: some View {
        avatars
            .opacity(badge.expiry.badgeOpacity)
            .accessibilityElement(children: .combine)
    }

    private var avatars: some View {
        HStack(spacing: Constants.avatarOverlap) {
            ForEach(shownPeople) { person in
                AvatarView.person(person.name, size: Constants.avatarSize)
                    .overlay(Circle().strokeBorder(ringColor, lineWidth: Constants.avatarRing))
                    .accessibilityLabel(person.name)
            }
            if hiddenCount > 0 {
                AvatarLabel(
                    text: L10n.Shared.moreRecipients(hiddenCount),
                    size: Constants.avatarSize,
                    color: Color.primaryInverted
                )
                .background(Circle().fill(Color.secondaryDS))
                .overlay(Circle().strokeBorder(ringColor, lineWidth: Constants.avatarRing))
            }
        }
    }
}

@MainActor
private func badgesPreview(expiry: ShareExpiryNotice?) -> some View {
    SharedAudienceBadgeRow(badges: [
        ShareBadge(id: "a", isAnyone: true, people: [], unnamedCount: 0, expiry: expiry),
        ShareBadge(
            id: "p",
            isAnyone: false,
            people: Share.previewShareableUsers.prefix(4).map {
                SharePerson(id: $0.id, name: $0.displayLabel)
            },
            unnamedCount: 1,
            expiry: expiry
        ),
    ])
    .padding()
    .background(Color.backgroundSecondary)
}

#Preview("Badges: live") {
    badgesPreview(expiry: nil)
}

#Preview("Badges: expired, dark") {
    badgesPreview(expiry: .expired)
        .preferredColorScheme(.dark)
}
