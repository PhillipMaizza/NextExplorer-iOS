import CoreModels
import Localization
import SwiftUI

public struct DSNoticeCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: DSToastMessage
    let onAction: () -> Void
    let onClose: () -> Void

    public init(_ message: DSToastMessage, onAction: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.message = message
        self.onAction = onAction
        self.onClose = onClose
    }

    public var body: some View {
        HStack(spacing: .space12) {
            if let icon = message.icon {
                Circle()
                    .fill(message.tint.opacity(.opacityFaint))
                    .frame(width: .size40, height: .size40)
                    .overlay {
                        icon
                            .resizable()
                            .scaledToFit()
                            .frame(width: .iconSmall, height: .iconSmall)
                            .foregroundStyle(message.tint)
                    }
                    .accessibilityHidden(true)
            } else {
                DSSpinner(size: .small)
            }
            VStack(alignment: .leading, spacing: .space2) {
                Text(message.text)
                    .type(.body2(.semibold))
                    .foregroundStyle(Color.primaryDS)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Toast.message)
                if let detail = message.detail {
                    Text(detail)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.secondaryDS)
                }
                if let actionTitle = message.actionTitle, message.action != nil {
                    Button(actionTitle, action: onAction)
                        .buttonStyle(DSPressableButtonStyle())
                        .type(.body2(.semibold))
                        .foregroundStyle(Color.accentText)
                        .padding(.top, .space4)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingControl
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .background {
            let shape = RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
            shape.fill(Color.regularRaisedSurface)
                .overlay(shape.fill(message.tint.opacity(.opacityFaint)))
                .overlay(shape.strokeBorder(message.tint.opacity(.opacityHalf), lineWidth: .borderWidthHairline))
                .elevation(.level4, alpha: colorScheme == .dark ? Elevation.defaultAlpha : 0)
        }
        .accessibilityElement(children: .contain)
    }

    private var trailingControl: some View {
        DSIconButton(IconKit.close, label: L10n.Common.close, size: .mini, tint: .secondaryDS, action: onClose)
            .accessibilityIdentifier(AccessibilityIdentifiers.Toast.close)
    }
}

#Preview("Failure with a reason") {
    DSNoticeCard(
        .notice("1 item could not be restored", reason: "The folder no longer exists", style: .failure),
        onAction: {},
        onClose: {}
    )
    .padding(.space16)
}

#Preview("Undo") {
    DSNoticeCard(
        .notice(
            "Restored",
            reason: "report.pdf is back in Documents",
            style: .success,
            actionTitle: "Undo",
            action: {}
        ),
        onAction: {},
        onClose: {}
    )
    .padding(.space16)
}
