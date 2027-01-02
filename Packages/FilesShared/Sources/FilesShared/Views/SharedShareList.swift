import AppStorageKeys
import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

private enum Constants {
    static let audienceSize: CGFloat = .size40
    static let pairAvatarSize: CGFloat = .size24
    static let pairAvatarRing: CGFloat = .size2
    /// Pulls the second avatar back over the first so the pair overlaps.
    static let pairAvatarOffset: CGFloat = -.size4
    static let copySize: CGFloat = .size40
    static let copyGlyphSize: CGFloat = .size16
}

/// The item sheet's root when the item has two or more shares: one row per share, oldest first.
/// A row pushes its share page; its round button copies the share link without opening it.
struct SharedShareList: View {
    let store: StoreOf<SharedFeature>
    let item: SharedFeature.Item
    let onCopied: (String) -> Void

    var body: some View {
        DSGroupedList {
            Section {
                ForEach(item.shares) { share in
                    NavigationLink(value: share.id) {
                        SharedShareListRow(
                            share: share,
                            badge: item.badges.first { $0.id == share.id },
                            notice: store.state.expiryNotice(for: share),
                            onCopy: { onCopied(share.copyShareLink(serverURL: store.serverURL)) }
                        )
                    }
                    .navigationLinkIndicatorVisibility(.hidden)
                    .disabled(store.deletingIDs.contains(share.id))
                }
            } header: {
                VStack(alignment: .leading, spacing: .space24) {
                    SharedDetailHero(
                        share: item.shares[0],
                        iconName: item.name,
                        title: item.title,
                        subtitle: subtitle,
                        serverURL: store.serverURL,
                        isByMe: true,
                        isExpired: item.isExpired,
                        onClose: { store.send(.detailDismissed) }
                    )
                    .padding(.horizontal, -ListSectionMetrics.sheetHeaderInset)
                    DSFieldLabel(L10n.Shared.shareCount(item.shares.count)).listTitleEdge()
                }
                .textCase(nil)
            }
        }
        .sharedSheetList()
        #if os(iOS)
            .toolbar(.hidden, for: .navigationBar)
        #endif
    }

    private var subtitle: String {
        SharedDetailHero.summary(of: item)
    }
}

private struct SharedShareListRow: View {
    let share: Share
    let badge: ShareBadge?
    let notice: ShareExpiryNotice?
    let onCopy: () -> Void

    @AppStorage(AppStorageKeys.dateDisplayFormat) private var dateFormatRaw = DateDisplayFormat.system.rawValue

    var body: some View {
        HStack(spacing: .space12) {
            audience
                .frame(width: Constants.audienceSize, height: Constants.audienceSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space2) {
                Text(title).type(.body2(.semibold), style: .primaryOnSurface)
                Text(status)
                    .type(.body3(.regular), style: notice.statusStyle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onCopy) {
                IconKit.copy
                    .resizable().scaledToFit()
                    .foregroundStyle(Color.accentText)
                    .frame(width: Constants.copyGlyphSize, height: Constants.copyGlyphSize)
                    .frame(width: Constants.copySize, height: Constants.copySize)
                    .background(Circle().fill(Color.accent.opacity(.opacityWash)))
                    .dsMinimumHitTarget()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(L10n.Shared.copyShareLink)
            DSChevron()
        }
        .padding(.vertical, .space4)
    }

    @ViewBuilder
    private var audience: some View {
        let people = badge?.people ?? []
        if share.sharingType == .anyone {
            SharedIconCircle(icon: IconKit.web)
        } else if people.count < 2 {
            // One known face fills the slot; none yet falls back to a people glyph.
            if let person = people.first {
                AvatarView.person(person.name, size: Constants.audienceSize)
            } else {
                SharedIconCircle(icon: IconKit.people)
            }
        } else {
            ZStack {
                ForEach(Array(people.prefix(2).enumerated()), id: \.element.id) { index, person in
                    AvatarView.person(person.name, size: Constants.pairAvatarSize)
                        .overlay(Circle().strokeBorder(Color.backgroundSecondary, lineWidth: Constants.pairAvatarRing))
                        .frame(
                            maxWidth: .infinity,
                            maxHeight: .infinity,
                            alignment: index == 0 ? .topLeading : .bottomTrailing
                        )
                        .offset(
                            x: index == 0 ? 0 : Constants.pairAvatarOffset,
                            y: index == 0
                                ? 0
                                : Constants.pairAvatarOffset
                        )
                }
            }
        }
    }

    private var title: String {
        share.trimmedLabel ?? share.sharingType.listTitle
    }

    private var status: String {
        let audience = share.sharingType.statusAudience(
            people: L10n.Shared.peopleCount(share.permittedUserIds?.count ?? 0)
        )
        return Self.line([audience, share.accessMode.shareLabel])
            + "\n" + Self.line(share.hasPassword ? [L10n.Shared.statusPassword, expiry] : [expiry])
    }

    private static func line(_ parts: [String]) -> String {
        let text = parts.formatted(.list(type: .and, width: .narrow))
        return text.prefix(1).localizedUppercase + text.dropFirst()
    }

    private var expiry: String {
        if let notice {
            return notice.badgeText
        }
        guard let expiresAt = share.expiresAt else { return L10n.Shared.neverExpires }
        let format = DateDisplayFormat(rawValue: dateFormatRaw) ?? .system
        return L10n.Shared.expiresUntil(format.string(from: expiresAt))
    }
}

#Preview("List: two shares") {
    sharedDetailPreview(.byMe, "personal:Work/Team Roadmap")
}

#Preview("List: live and expired, dark") {
    sharedDetailPreview(
        .byMe,
        "personal:Clients/Northwind Traders International/Proposals and Contracts/2027/Quarterly financial statements and board presentation final v3.pdf"
    )
    .preferredColorScheme(.dark)
}

#Preview("List: deleting one") {
    sharedDetailPreview(.byMe, "personal:Work/Team Roadmap") { $0.deletingIDs = ["s6"] }
}

#Preview("List: one recipient and an unresolved one") {
    sharedDetailPreview(.byMe, "personal:Documents/Bills/Electricity") { state in
        for (id, users) in [("p1", ["u6"]), ("p2", ["u99"])] {
            let base = Share.previewCard(target: .users)
            state.byMe.append(Share(
                id: id, shareToken: base.shareToken, ownerId: base.ownerId, sourcePath: base.sourcePath,
                sourceSpace: "personal", isDirectory: true, accessMode: .readonly, sharingType: .users,
                hasPassword: false, permittedUserIds: users, createdAt: Date(), updatedAt: Date()
            ))
        }
    }
}
