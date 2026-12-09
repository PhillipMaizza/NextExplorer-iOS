import CoreModels
import DesignSystem
import Localization
import SwiftUI

private enum Metrics {
    static let bubble: CGFloat = 28
    static let collapsedLimit = 4
    static let shape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
}

private struct RowBubble: View {
    let icon: Image

    var body: some View {
        icon
            .iconFrame(.iconSmall)
            .foregroundStyle(Color.regularChromeSecondary)
            .frame(width: Metrics.bubble, height: Metrics.bubble)
            .background(Circle().fill(Color.regularSegment))
            .accessibilityHidden(true)
    }
}

private struct RowText: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(title)
                .type(.body3(.semibold))
                .lineLimit(1)
            Text(detail)
                .type(.caption(.regular), style: .secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ShareAudienceRow: View {
    let target: ShareTarget
    let recipients: [User]

    @State private var disclosure = DisclosureState.collapsed

    private var hiddenCount: Int {
        disclosure.isExpanded ? .zero : max(recipients.count - Metrics.collapsedLimit, .zero)
    }

    var body: some View {
        if target == .users, !recipients.isEmpty {
            DSFlowLayout(horizontalSpacing: .space8, verticalSpacing: .space8) {
                ForEach(recipients.prefix(recipients.count - hiddenCount)) { pill($0).regularDialogPop() }
                if recipients.count > Metrics.collapsedLimit {
                    toggle
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.space12)
            .background(Metrics.shape.fill(Color.regularRow))
        } else {
            HStack(spacing: .space12) {
                RowBubble(icon: target.icon)
                RowText(
                    title: target.title,
                    detail: target.createdDetail
                )
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space12)
            .background(Metrics.shape.fill(Color.regularRow))
        }
    }

    private var toggle: some View {
        Button {
            withAnimation(DSMotion.listDiff) { disclosure.toggle() }
        } label: {
            HStack(spacing: .space4) {
                if hiddenCount > 0 {
                    Text(L10n.Shared.moreRecipients(hiddenCount)).type(.body3(.semibold))
                }
                Text(disclosure.toggleTitle)
                    .type(.body3(.regular), style: .secondary)
            }
            .padding(.horizontal, .space12)
            .frame(minHeight: Metrics.bubble)
            .padding(.vertical, .space4)
            .background(Capsule().strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func pill(_ user: User) -> some View {
        SharePersonLabel(
            name: user.displayLabel,
            email: user.email,
            avatarSize: Metrics.bubble,
            nameType: .body3(.semibold)
        )
        .padding(.leading, .space4)
        .padding(.trailing, .space12)
        .padding(.vertical, .space4)
        .background(Capsule().fill(Color.regularSegment))
    }
}

struct ShareDirectLinkRow: View {
    let share: Share
    let link: URL
    @Binding var mode: DirectLinkMode

    var body: some View {
        if let choice = share.directLinkChoices.first(where: { $0.mode == mode }) ?? share.directLinkChoices.first {
            VStack(alignment: .leading, spacing: .space8) {
                if share.directLinkChoices.count > 1 {
                    DSSegmentedControl(
                        L10n.CreateShare.directLinkMode,
                        options: share.directLinkChoices,
                        selection: Binding(get: { choice }, set: { mode = $0.mode }),
                        isFullWidth: true,
                        label: \.title
                    )
                }
                ZStack {
                    CopyBox(link.absoluteString, icon: share.outlineIcon)
                        .id(link)
                        .transition(.opacity)
                }
                HStack(alignment: .center, spacing: .space4) {
                    IconKit.info
                        .iconFrame(.iconXSmall)
                        .accessibilityHidden(true)
                    Text(choice.detail)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }
                .type(.caption(.regular), style: .secondary)
            }
            .animation(DSMotion.stateFade, value: mode)
        }
    }
}

struct ShareSettingsChips: View {
    let share: Share

    var body: some View {
        HStack(spacing: .space8) {
            IconChip(icon: share.accessChoice.icon, tone: .gray, help: share.accessChoice.title)
            if share.hasPassword {
                IconChip(icon: IconKit.lock, tone: .amber, help: L10n.Common.password)
            }
            if let expiresAt = share.expiresAt {
                let date = expiresAt.formatted(date: .abbreviated, time: time(for: expiresAt))
                DSChip(text: date, tone: .amber, icon: IconKit.calendar)
                    .help(L10n.ApiTokens.expires(date))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func time(for date: Date) -> Date.FormatStyle.TimeStyle {
        Calendar.current.isDateInToday(date) ? .shortened : .omitted
    }
}

#Preview("Audience rows") {
    VStack(spacing: .space16) {
        ShareAudienceRow(target: .anyone, recipients: [])
        ShareAudienceRow(target: .users, recipients: Array(Share.previewShareableUsers.prefix(1)))
        ShareAudienceRow(target: .users, recipients: Share.previewShareableUsers)
    }
    .padding(InspectorMetrics.padding)
    .frame(width: FormSheetMetrics.width)
    .background(Color.regularCard)
}

#Preview("Settings chips") {
    VStack(alignment: .leading, spacing: .space16) {
        ShareSettingsChips(share: .previewCard())
        ShareSettingsChips(share: .previewCard(hasPassword: true))
        ShareSettingsChips(share: .previewCard(
            hasPassword: true,
            expiresAt: Date().addingTimeInterval(86_400 * 7)
        ))
    }
    .padding(InspectorMetrics.padding)
    .frame(width: FormSheetMetrics.width)
    .background(Color.regularCard)
}

#Preview("Direct link row") {
    ShareDirectLinkRow(
        share: Share.previewSharedByMe[0],
        link: sharedPreviewServerURL,
        mode: .constant(.auto)
    )
    .padding(InspectorMetrics.padding)
    .frame(width: FormSheetMetrics.width)
    .background(Color.regularCard)
}
