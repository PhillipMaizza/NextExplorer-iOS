import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import SwiftUI

enum SharedRowMetrics {
    static let deletingOpacity: Double = .opacityDim
}

private enum Constants {
    static let iconSize: CGFloat = .size32
    static let titleLines = 3
    static var dividerInset: CGFloat {
        .space16 + iconSize + .space12
    }

    static let sharerAvatarSize: CGFloat = 20
}

/// One shared file or folder on the Shared list: icon, name and parent folder, who each share
/// reaches in the top right corner (By me) or the sharer under the name (With me), and the
/// nearest countdown on its own line. Tap opens the item sheet.
struct SharedItemRow: View {
    let item: SharedFeature.Item
    let serverURL: URL
    let isByMe: Bool
    let isDeleting: Bool
    var shouldShowDivider = false
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: .space12) {
                SharedItemIcon(share: item.shares[0], name: item.name, serverURL: serverURL, isByMe: isByMe)
                    .frame(width: Constants.iconSize, height: Constants.iconSize)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(item.title)
                        .type(.body2(.semibold), style: item.isExpired ? .secondary : .primaryOnSurface)
                        .lineLimit(Constants.titleLines)
                        .fixedSize(horizontal: false, vertical: true)
                    locationText
                    sharerAndExpiry
                }
                .frame(maxWidth: .infinity, minHeight: Constants.iconSize, alignment: .leading)
                if isByMe {
                    SharedAudienceBadgeRow(badges: item.badges)
                }
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space16)
            .glowsWhenRedacted()
            .overlay(alignment: .top) {
                if shouldShowDivider {
                    Divider()
                        .padding(.leading, Constants.dividerInset)
                        .padding(.trailing, .space16)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DSPressableButtonStyle())
        .disabled(isDeleting)
    }

    private var sharerAndExpiry: some View {
        HStack(spacing: .space8) {
            if !isByMe, let sharer = item.badges.first?.people.first {
                AvatarView.person(sharer.name, size: Constants.sharerAvatarSize)
                    .accessibilityHidden(true)
                HStack(spacing: .zero) {
                    Text(sharer.name)
                        .type(.body3(.regular), style: .secondary)
                        .lineLimit(1)
                    if hasExpiryText {
                        Text(verbatim: InspectorMetrics.separator)
                            .type(.body3(.regular), style: .secondary)
                    }
                    countdown
                }
            } else {
                countdown
            }
        }
        .padding(.top, isByMe ? .zero : .space4)
    }

    @ViewBuilder
    private var countdown: some View {
        if item.isExpired {
            Text(L10n.Shared.metaExpired)
                .type(.caption(.semibold), style: .error)
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: .zero) {
                    daysLeftText
                    if daysLeft != nil, expiredCount > 0 {
                        Text(verbatim: InspectorMetrics.separator)
                            .type(.caption(.regular), style: .secondary)
                    }
                    linksExpiredText
                }
                .fixedSize()
                VStack(alignment: .leading, spacing: .zero) {
                    daysLeftText
                    linksExpiredText
                }
            }
        }
    }

    @ViewBuilder
    private var daysLeftText: some View {
        if let daysLeft {
            Text(L10n.Shared.daysLeft(daysLeft))
                .type(.caption(.semibold), style: .warning)
        }
    }

    @ViewBuilder
    private var linksExpiredText: some View {
        if expiredCount > 0 {
            Text(L10n.Shared.linksExpired(expiredCount))
                .type(.caption(.semibold), style: .error)
        }
    }

    private var expiredCount: Int {
        item.badges.count { $0.expiry == .expired }
    }

    private var hasExpiryText: Bool {
        item.isExpired || daysLeft != nil || expiredCount > 0
    }

    @ViewBuilder
    private var locationText: some View {
        if let location = item.location {
            Text(PathTrail.text(location))
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.head)
        }
    }

    /// The soonest countdown among the shares still live.
    private var daysLeft: Int? {
        item.badges.compactMap { badge -> Int? in
            if case let .daysLeft(days) = badge.expiry {
                return days
            }
            return nil
        }
        .min()
    }
}

struct SharedItemIcon: View {
    let share: Share
    let name: String
    let serverURL: URL
    let isByMe: Bool

    var body: some View {
        if share.isDirectory {
            FolderTile(size: Constants.iconSize)
        } else if let thumbnailPath {
            ThumbnailImage(
                serverURL: serverURL,
                path: thumbnailPath,
                signature: "\(share.updatedAt.timeIntervalSince1970)",
                fallbackIcon: IconKit.document,
                fallbackKind: kind,
                iconTint: Color.secondaryDS
            )
            .clipShape(RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous))
        } else {
            FileTypeIcon(kind: kind)
        }
    }

    private var kind: String {
        (name as NSString).pathExtension
    }

    /// Only By me carries the full path, and only images have a server thumbnail.
    private var thumbnailPath: String? {
        guard isByMe, let path = share.sourcePath, !path.isEmpty,
              FileItem.isImageKind(kind) || FileItem.isRawImageKind(kind) else { return nil }
        return path
    }
}

@MainActor
private func itemRowsPreview(segment: SharedFeature.Segment) -> some View {
    let state = sharedPreviewState()
    let items = state.items(for: segment)
    return ScrollView {
        VStack(spacing: 0) {
            ForEach(items) { item in
                SharedItemRow(
                    item: item,
                    serverURL: state.serverURL,
                    isByMe: segment == .byMe,
                    isDeleting: false,
                    onTap: {}
                )
                Divider()
            }
        }
        .background(Color.backgroundSecondary)
    }
    .background(Color.backgroundPrimary)
}

#Preview("Rows: By me") {
    itemRowsPreview(segment: .byMe)
}

#Preview("Rows: By me, dark") {
    itemRowsPreview(segment: .byMe)
        .preferredColorScheme(.dark)
}

#Preview("Rows: With me") {
    itemRowsPreview(segment: .withMe)
}
