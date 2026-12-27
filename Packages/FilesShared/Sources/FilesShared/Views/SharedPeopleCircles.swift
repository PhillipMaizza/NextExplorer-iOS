import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let circleSize: CGFloat = .size40
}

/// Who a share reaches, in the item sheet: a globe and a line for a public link, otherwise each
/// person as a circle in a row that scrolls sideways. A recipient whose name has not resolved
/// shows as Someone.
struct SharedPeopleCircles: View {
    let badge: ShareBadge

    /// Named people first, then one entry per unresolved recipient.
    private var entries: [SharePerson?] {
        badge.people.map(Optional.some) + Array(repeating: nil, count: badge.unnamedCount)
    }

    var body: some View {
        if badge.isAnyone {
            HStack(spacing: .space12) {
                SharedIconCircle(icon: IconKit.web)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(L10n.Shared.anyoneWithLink).type(.body2(.semibold), style: .primaryOnSurface)
                    Text(L10n.Shared.noAccountNeeded).type(.body3(.regular), style: .secondary)
                }
            }
            .padding(.space16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        } else if badge.hasSingleRecipient {
            singleRecipient
        } else {
            people
        }
    }

    private var singleRecipient: some View {
        HStack(spacing: .space12) {
            if let person = badge.people.first {
                AvatarView.person(person.name, size: Constants.circleSize)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(person.name).type(.body2(.semibold), style: .primaryOnSurface)
                }
            } else {
                SharedIconCircle(icon: IconKit.person)
                Text(L10n.Shared.sharedByUnknown).type(.body2(.semibold), style: .primaryOnSurface)
            }
        }
        .padding(.space16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var people: some View {
        SharePeopleStrip {
            ForEach(Array(entries.enumerated()), id: \.offset) { _, person in
                if let person {
                    SharePersonTile(name: person.name)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(person.name)
                } else {
                    SharePersonTile(caption: L10n.Shared.sharedByUnknown) { SharedIconCircle(icon: IconKit.person) }
                        .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

@MainActor
private func peoplePreview(_ badge: ShareBadge) -> some View {
    SharedPeopleCircles(badge: badge)
        .background(Color.backgroundSecondary)
        .padding()
        .background(Color.backgroundPrimary)
}

#Preview("People: anyone") {
    peoplePreview(ShareBadge(id: "a", isAnyone: true, people: [], unnamedCount: 0, expiry: nil))
}

#Preview("People: named and unresolved") {
    peoplePreview(ShareBadge(
        id: "p",
        isAnyone: false,
        people: Share.previewShareableUsers.prefix(6).map {
            SharePerson(id: $0.id, name: $0.displayLabel)
        },
        unnamedCount: 2,
        expiry: nil
    ))
}

#Preview("People: dark") {
    peoplePreview(ShareBadge(
        id: "d",
        isAnyone: false,
        people: [SharePerson(id: "u4", name: "Jonas Keller")],
        unnamedCount: 0,
        expiry: nil
    ))
    .preferredColorScheme(.dark)
}

#Preview("People: more than ten") {
    peoplePreview(ShareBadge(
        id: "m",
        isAnyone: false,
        people: (1 ... 14).map { SharePerson(id: "u\($0)", name: "Person \($0)") },
        unnamedCount: 1,
        expiry: nil
    ))
}
