import CoreModels
import DesignSystem
import FilesShareLinks
import Localization
import SwiftUI

/// The top of the item sheet: the item's icon, a title and one line under it. Sits in
/// its own clear list row so it scrolls with the facts below.
struct SharedDetailHero: View {
    let share: Share
    let iconName: String
    let title: String
    let subtitle: String?
    let serverURL: URL
    let isByMe: Bool
    let isExpired: Bool

    var onClose: (() -> Void)?

    var body: some View {
        if let onClose {
            DSSheetHeader(
                icon: IconKit.folder,
                title: title,
                titleLineLimit: nil,
                message: subtitle,
                closeAccessibilityLabel: L10n.Common.close,
                leading: AnyView(tile),
                onClose: onClose
            )
        } else {
            VStack(alignment: .leading, spacing: .space8) {
                tile.padding(.bottom, .space8)
                Text(title)
                    .type(.headline3, style: .primaryOnSurface)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle).type(.body2(.regular), style: .secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    private var tile: some View {
        Group {
            if share.isDirectory {
                FolderTile(size: EmptyGuideTile.cardSize)
            } else {
                SharedItemIcon(share: share, name: iconName, serverURL: serverURL, isByMe: isByMe)
                    .frame(width: EmptyGuideTile.cardSize, height: EmptyGuideTile.cardSize)
            }
        }
        .dimmedWhenExpired(isExpired)
        .overlay(alignment: .bottomTrailing) {
            if isExpired {
                IconKit.error
                    .iconFrame(.iconSmall)
                    .foregroundStyle(Color.negative)
                    .padding(.space4)
                    .background(Circle().fill(Color.backgroundPrimary))
                    .offset(x: .space8, y: .space8)
            }
        }
        .accessibilityHidden(true)
    }

    static func fullPath(of share: Share) -> String? {
        guard let path = share.trimmedSourcePath, !path.isEmpty else { return nil }
        return path
    }

    /// The full path and every share's downloads together, for an item with several shares.
    static func summary(of item: SharedFeature.Item) -> String {
        let downloads = L10n.Shared.downloadCount(item.downloadCount)
        guard let path = fullPath(of: item.shares[0]) else { return downloads }
        return L10n.Shared.statusStep(path, downloads)
    }
}

#Preview("Hero: folder") {
    SharedDetailHero(
        share: .previewCard(isDirectory: true),
        iconName: "Team Roadmap",
        title: "Team Roadmap",
        subtitle: "Work/Team Roadmap",
        serverURL: URL(fileURLWithPath: "/"),
        isByMe: true,
        isExpired: false
    )
    .padding()
    .background(Color.backgroundPrimary)
}

#Preview("Hero: expired file, dark") {
    SharedDetailHero(
        share: .previewCard(expiresAt: Date().addingTimeInterval(-3600), sourcePath: "Design/Brand/Logo final.png"),
        iconName: "Logo final.png",
        title: "Logo final.png",
        subtitle: "/Design/Brand/Logo final.png",
        serverURL: URL(fileURLWithPath: "/"),
        isByMe: true,
        isExpired: true
    )
    .padding()
    .background(Color.backgroundPrimary)
    .preferredColorScheme(.dark)
}
