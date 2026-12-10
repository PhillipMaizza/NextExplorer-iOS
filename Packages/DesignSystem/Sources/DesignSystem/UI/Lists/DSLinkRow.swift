import SwiftUI

public struct DSLinkRow: View {
    public enum Style: Sendable {
        case filled
        case outlined
    }

    private let title: String
    private let subtitle: String?
    private let icon: Image
    private let style: Style
    private let action: () -> Void
    @Environment(\.regularInsetFill) private var insetFill

    public init(
        _ title: String,
        subtitle: String? = nil,
        icon: Image,
        style: Style = .filled,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: .space12) {
                EmptyGuideTile(icon: icon, size: .size36)
                VStack(alignment: .leading, spacing: .space2) {
                    Text(title).type(.body2(.semibold))
                    if let subtitle {
                        Text(subtitle).type(.body3(.regular), style: .secondary)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                IconKit.chevronRight
                    .resizable()
                    .scaledToFit()
                    .frame(width: .iconXSmall, height: .iconXSmall)
                    .foregroundStyle(Color.tertiaryText)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.primaryDS)
            .padding(.horizontal, .space12)
            .padding(.vertical, .space8)
            .frame(minHeight: .size56)
            .background(background)
            .contentShape(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous))
        }
        .buttonStyle(DSPressableButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    @ViewBuilder
    private var background: some View {
        let shape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
        switch style {
        case .filled:
            shape.fill(insetFill)
        case .outlined:
            shape.strokeBorder(Color.regularLine, lineWidth: .borderWidthHairline)
        }
    }
}

#Preview("Link rows") {
    VStack(spacing: .space16) {
        DSLinkRow(
            "Add Certificate",
            subtitle: "Only if your server asks for one",
            icon: IconKit.shield,
            style: .outlined
        ) {}
        DSLinkRow("Trouble signing in?", subtitle: "Share sign in log", icon: IconKit.document) {}
        DSLinkRow("No subtitle", icon: IconKit.help) {}
    }
    .padding(.space24)
    .background(Color.regularCard)
}
