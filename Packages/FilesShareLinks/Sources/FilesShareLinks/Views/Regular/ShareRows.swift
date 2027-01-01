import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

private enum Metrics {
    static let avatarSize: CGFloat = .size24
    static let personRowHeight: CGFloat = 42
    static let anyoneTint = Color.categoricalPalette[0]
    static let anyoneIconSize: CGFloat = .size36
    static let valueMinimumScale: CGFloat = 0.8
    static let valueLineLimit = 2
    static let anyoneTintOpacity: Double = .opacityWash
}

public struct ShareAnyoneRow: View {
    var onLimit: (() -> Void)?

    public init(onLimit: (() -> Void)? = nil) {
        self.onLimit = onLimit
    }

    public var body: some View {
        HStack(spacing: .space12) {
            IconKit.web
                .iconFrame(.iconSmall)
                .foregroundStyle(Metrics.anyoneTint)
                .frame(width: Metrics.anyoneIconSize, height: Metrics.anyoneIconSize)
                .background(
                    Metrics.anyoneTint.opacity(Metrics.anyoneTintOpacity),
                    in: RoundedRectangle(cornerRadius: .radiusSmall, style: .continuous)
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space2) {
                Text(L10n.ShareTarget.anyone)
                    .type(.body3(.semibold))
                    .lineLimit(1)
                Text(L10n.Shared.noAccountNeeded)
                    .type(.caption(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: .space8)
            if let onLimit {
                Button(L10n.Shared.limit, action: onLimit)
                    .buttonStyle(.plain)
                    .type(.body3(.semibold))
                    .foregroundStyle(Color.accentText)
            }
        }
        .padding(.vertical, .space8)
        .frame(minHeight: InspectorMetrics.rowHeight)
    }
}

public struct ShareStatTile: View {
    let value: String
    let label: String

    public init(value: String, label: String) {
        self.value = value
        self.label = label
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: .space2) {
            Text(value)
                .type(.body2(.semibold))
                .lineLimit(Metrics.valueLineLimit)
                .minimumScaleFactor(Metrics.valueMinimumScale)
                .fixedSize(horizontal: false, vertical: true)
            Text(label)
                .type(.caption(.regular), style: .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, .space8)
        .frame(
            maxWidth: .infinity,
            minHeight: InspectorMetrics.tileHeight,
            maxHeight: .infinity,
            alignment: .topLeading
        )
        .padding(.horizontal, .space12)
        .regularGroupedRows()
        .accessibilityElement(children: .combine)
    }
}

struct SharePersonLabel: View {
    let name: String
    let email: String?
    let avatarSize: CGFloat
    var nameType = Typography.TextType.body3(.regular)
    var nameLineLimit = 1

    var body: some View {
        HStack(spacing: .space8) {
            AvatarView.person(name, size: avatarSize)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .zero) {
                Text(name)
                    .type(nameType)
                    .lineLimit(nameLineLimit)
                    .fixedSize(horizontal: false, vertical: true)
                if let email {
                    Text(email)
                        .type(.caption(.regular), style: .secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

public struct SharePersonRow: View {
    let name: String
    let email: String?

    public init(name: String, email: String?) {
        self.name = name
        self.email = email
    }

    public var body: some View {
        HStack(spacing: .zero) {
            SharePersonLabel(name: name, email: email, avatarSize: Metrics.avatarSize)
                .textSelection(.enabled)
            Spacer(minLength: .zero)
        }
        .padding(.vertical, .space8)
        .frame(minHeight: Metrics.personRowHeight)
    }
}

public struct InspectorControlRow<Control: View>: View {
    let label: String
    @ViewBuilder let control: () -> Control

    public init(label: String, @ViewBuilder control: @escaping () -> Control) {
        self.label = label
        self.control = control
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: .space12) {
                title
                Spacer(minLength: .space8)
                control()
            }
            VStack(alignment: .leading, spacing: .space8) {
                title
                control()
            }
            .padding(.vertical, .space8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: InspectorMetrics.rowHeight)
    }

    private var title: some View {
        Text(label)
            .type(.body3(.regular), style: .secondary)
            .fixedSize()
    }
}

public struct InspectorPermissionRow: View {
    let item: SharePermissionSwitch
    let isOn: Bool
    var onChange: (@MainActor @Sendable (Bool) -> Void)?

    public init(item: SharePermissionSwitch, isOn: Bool, onChange: (@MainActor @Sendable (Bool) -> Void)? = nil) {
        self.item = item
        self.isOn = isOn
        self.onChange = onChange
    }

    public var body: some View {
        HStack(spacing: .space8) {
            item.icon
                .resizable()
                .scaledToFit()
                .frame(width: ActionMenuMetrics.iconSize, height: ActionMenuMetrics.iconSize)
                .foregroundStyle(Color.regularChromeSecondary)
                .accessibilityHidden(true)
            Text(item.title)
                .type(.body3(.regular), style: .secondary)
                .fixedSize()
            Spacer(minLength: .space8)
            if let onChange {
                DSValueToggle(item.title, isOn: isOn, onChange: onChange)
                    .labelsHidden()
                    .toggleStyle(.regularSwitch)
            } else {
                Text(isOn ? L10n.Common.on : L10n.Common.off).type(.body3(.regular))
            }
        }
        .frame(minHeight: InspectorMetrics.rowHeight)
    }
}

#Preview("Stat tiles and rows") {
    let facts = SharedShareFacts(share: Share.previewSharedByMe[0], notice: nil, dateFormat: .system)
    let user = Share.previewShareableUsers[0]
    VStack(alignment: .leading, spacing: .space16) {
        HStack(alignment: .top, spacing: .space8) {
            ShareStatTile(value: facts.downloads, label: L10n.Shared.metaDownloads)
            ShareStatTile(value: facts.lastOpenedShort, label: L10n.Shared.metaLastOpened)
            ShareStatTile(value: facts.created, label: L10n.Shared.metaShared)
        }
        InspectorGroup {
            SharePersonRow(name: user.displayLabel, email: user.email)
            SharePersonRow(name: user.username, email: nil)
        }
        InspectorGroup {
            ShareAnyoneRow {}
        }
    }
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}

#Preview("Control row, short and stacked") {
    InspectorGroup {
        InspectorControlRow(label: L10n.MacSettings.permission) {
            Text(L10n.CreateShare.accessCanDownload).type(.body2(.regular))
        }
        InspectorControlRow(label: L10n.MacSettings.permission) {
            Text(verbatim: "Yalnızca görüntüleme, yalnızca görüntüleme").type(.body2(.regular)).fixedSize()
        }
    }
    .padding(InspectorMetrics.padding)
    .frame(width: InspectorMetrics.width)
    .background(Color.regularCard)
}
