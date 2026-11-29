import SwiftUI

private enum Metrics {
    static let iconSize: CGFloat = .iconSmall
    static let fillAlpha: Double = .opacityFaint
}

/// A full width inline notice: a leading `info` glyph and an attention styled message on an
/// amber tinted rounded background. The calmer sibling of `DSErrorCard`: for a heads up the
/// user should read but that isn't a failure (an insecure connection, a caveat about a
/// setting).
public struct DSInfoCard: View {
    private let message: String
    private let title: String?
    private let icon: Image
    private let actionTitle: String?
    private let action: (() -> Void)?

    public init(_ message: String) {
        self.message = message
        title = nil
        icon = IconKit.info
        actionTitle = nil
        action = nil
    }

    public init(
        title: String,
        message: String,
        icon: Image,
        actionTitle: String,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.message = message
        self.icon = icon
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        if let title {
            titled(title)
        } else {
            DSNoticeCard(icon: icon, tint: .attention, style: .warning, message: message)
        }
    }

    private func titled(_ title: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: .space12) {
            icon
                .resizable()
                .scaledToFit()
                .frame(width: Metrics.iconSize, height: Metrics.iconSize)
                .foregroundStyle(Color.accentText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: .space4) {
                Text(title).type(.body2(.semibold))
                Text(message).type(.body3(.regular), style: .secondary)
                if let actionTitle, let action {
                    Button(actionTitle, action: action)
                        .type(.body2(.semibold))
                        .foregroundStyle(Color.accentText)
                        .buttonStyle(DSPressableButtonStyle())
                        .frame(minHeight: .size44)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.top, .space16)
        .padding(.horizontal, .space16)
        .padding(.bottom, .space4)
        .background(
            RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
                .fill(Color.attention.opacity(Metrics.fillAlpha))
        )
    }
}

#Preview {
    VStack(spacing: .space16) {
        DSInfoCard(
            "This connection isn't encrypted. Your password and session are sent in the clear over the local network."
        )
        DSInfoCard("Short note.")
        DSInfoCard(
            title: "Lost your phone?",
            message: "Use one of the recovery codes you saved.",
            icon: IconKit.key,
            actionTitle: "Use a recovery code instead"
        ) {}
    }
    .padding()
    .background(Color.backgroundPrimary)
}
