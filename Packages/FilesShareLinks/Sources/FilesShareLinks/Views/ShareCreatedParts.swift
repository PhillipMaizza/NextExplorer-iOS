import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .size16
    static let avatarSize: CGFloat = .size32
    static let padding: CGFloat = .space12
}

struct ShareFactTile: View {
    let label: String
    let value: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(label)
            VStack(alignment: .leading, spacing: .space4) {
                Text(value)
                    .type(.body2(.semibold), style: .primaryOnSurface)
                    .lineLimit(1)
                if let detail {
                    Text(detail).type(.caption(.regular), style: .secondary).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.padding)
            .padding(.vertical, .space16)
            .background(RoundedRectangle(cornerRadius: .radiusCard).fill(Color.backgroundSecondary))
        }
        .accessibilityElement(children: .combine)
    }
}

struct ShareRecipientList: View {
    let title: String
    let audienceTitle: String
    let audienceIcon: Image
    let recipients: [User]

    var body: some View {
        VStack(alignment: .leading, spacing: .space8) {
            DSFieldLabel(title).cardTitleEdge()
            Group {
                if recipients.isEmpty {
                    audienceRow
                } else {
                    people
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.backgroundSecondary)
            .clipShape(RoundedRectangle(cornerRadius: .radiusCard))
        }
    }

    private var audienceRow: some View {
        HStack(spacing: .space12) {
            audienceIcon
                .resizable().scaledToFit()
                .foregroundStyle(Color.accentText)
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                .frame(width: Metrics.avatarSize, height: Metrics.avatarSize)
                .background(Circle().fill(Color.accent.opacity(.opacityFaint)))
            Text(audienceTitle).type(.body2(.regular), style: .primaryOnSurface).lineLimit(1)
        }
        .padding(Metrics.padding)
    }

    private var people: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: .space12) {
                ForEach(recipients) { user in
                    SharePersonTile(name: user.displayLabel)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(user.displayLabel)
                }
            }
            .padding(.space16)
        }
        .scrollIndicators(.hidden)
    }
}

#Preview("Created parts") {
    VStack(spacing: .space12) {
        CopyField("https://files.example.com/share/abc123") {}
        HStack(spacing: .space12) {
            ShareFactTile(label: "Expires", value: "24 Dec 2026", detail: "18:01, in 7 days")
            ShareFactTile(label: "Access", value: "Can download", detail: "Open and download.")
        }
        ShareRecipientList(
            title: "Shared with",
            audienceTitle: "Anyone with the link",
            audienceIcon: IconKit.link,
            recipients: []
        )
    }
    .padding(.space16)
}
