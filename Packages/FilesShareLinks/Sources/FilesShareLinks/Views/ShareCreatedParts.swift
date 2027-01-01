import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let fieldHeight: CGFloat = .size48
    static let iconSize: CGFloat = .iconSmall
    static let avatarSize: CGFloat = .size32
    static let copyHitSize: CGFloat = .size36
    static let padding: CGFloat = .space12
}

struct CreatedLinkField: View {
    let value: String
    let isCopied: Bool
    let onCopy: () -> Void

    var body: some View {
        HStack(spacing: .space8) {
            Text(value)
                .type(.body3(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onCopy) {
                (isCopied ? IconKit.checkmark : IconKit.copy)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(isCopied ? Color.positive : Color.accent)
                    .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                    .frame(width: Metrics.copyHitSize, height: Metrics.copyHitSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(DSPressableButtonStyle())
            .accessibilityLabel(isCopied ? L10n.Common.copied : L10n.Common.copy)
        }
        .padding(.leading, Metrics.padding)
        .padding(.trailing, .space4)
        .frame(height: Metrics.fieldHeight)
        .background(RoundedRectangle(cornerRadius: .radiusControl).fill(Color.backgroundSecondary))
    }
}

struct ShareFactTile: View {
    let icon: Image
    let label: String
    let value: String
    let detail: String?

    var body: some View {
        VStack(alignment: .leading, spacing: .space4) {
            HStack(spacing: .space4) {
                icon
                    .resizable().scaledToFit()
                    .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                Text(label).type(.caption(.regular), style: .secondary)
            }
            .foregroundStyle(Color.secondaryDS)
            Text(value)
                .type(.body2(.semibold), style: .primaryOnSurface)
                .lineLimit(1)
            if let detail {
                Text(detail).type(.caption(.regular), style: .secondary).lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Metrics.padding)
        .background(RoundedRectangle(cornerRadius: .radiusCard).fill(Color.backgroundSecondary))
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
            DSFieldLabel(title, uppercased: false)
            VStack(spacing: .space12) {
                if recipients.isEmpty {
                    row(name: audienceTitle) {
                        audienceIcon
                            .resizable().scaledToFit()
                            .foregroundStyle(Color.accent)
                            .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                            .frame(width: Metrics.avatarSize, height: Metrics.avatarSize)
                            .background(Circle().fill(Color.accent.opacity(.opacityFaint)))
                    }
                } else {
                    ForEach(recipients) { user in
                        row(name: user.displayLabel) { AvatarView.person(user.displayLabel, size: Metrics.avatarSize) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Metrics.padding)
            .background(RoundedRectangle(cornerRadius: .radiusCard).fill(Color.backgroundSecondary))
        }
    }

    private func row(name: String, @ViewBuilder avatar: () -> some View) -> some View {
        HStack(spacing: .space12) {
            avatar()
            Text(name).type(.body2(.regular), style: .primaryOnSurface).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

#Preview("Created parts") {
    VStack(spacing: .space12) {
        CreatedLinkField(value: "https://files.example.com/share/abc123", isCopied: false, onCopy: {})
        HStack(spacing: .space12) {
            ShareFactTile(icon: IconKit.calendar, label: "Expires", value: "24 Dec 2026", detail: "18:01, in 7 days")
            ShareFactTile(icon: IconKit.lock, label: "Access", value: "Can download", detail: "Open and download.")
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
