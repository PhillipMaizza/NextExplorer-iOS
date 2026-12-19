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
        HStack(alignment: .top, spacing: .space12) {
            halo
            VStack(alignment: .leading, spacing: .space4) {
                Text(message.text)
                    .type(.body2(.semibold))
                    .foregroundStyle(Color.primaryDS)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Toast.message)
                if let transfer = message.transfer {
                    transferProgress(transfer)
                } else if let detail = message.detail {
                    Text(detail)
                        .type(.body3(.regular))
                        .foregroundStyle(Color.secondaryDS)
                }
                actionButton
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: .size40, alignment: .leading)
            DSIconButton(IconKit.close, label: L10n.Common.close, size: .mini, tint: .secondaryDS, action: onClose)
                .frame(height: .size40)
                .accessibilityIdentifier(AccessibilityIdentifiers.Toast.close)
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .background {
            let shape = RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
            shape.fill(Color.regularRaisedSurface)
                .overlay(shape.fill(message.tint.opacity(.opacityFaint)))
                .overlay(shape.strokeBorder(message.tint.opacity(.opacityHalf), lineWidth: .borderWidthHairline))
                .elevation(.level4, alpha: colorScheme == .dark ? Elevation.defaultAlpha : 0)
        }
        .accessibilityElement(children: .contain)
    }

    private var halo: some View {
        Circle()
            .fill(message.tint.opacity(.opacityFaint))
            .frame(width: .size40, height: .size40)
            .overlay {
                if let icon = message.icon {
                    icon
                        .resizable()
                        .scaledToFit()
                        .frame(width: .iconSmall, height: .iconSmall)
                        .foregroundStyle(message.tint)
                } else {
                    DSSpinner(size: .small)
                }
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func transferProgress(_ transfer: DSToastMessage.Transfer) -> some View {
        Group {
            if let fraction = transfer.fraction {
                ProgressView(value: fraction)
            } else {
                ProgressView()
            }
        }
        .progressViewStyle(.linear)
        .tint(Color.positive)
        .padding(.vertical, .space4)
        if let fraction = transfer.fraction {
            Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                .type(.caption(.regular))
                .foregroundStyle(Color.secondaryDS)
                .monospacedDigit()
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        if let transfer = message.transfer {
            actionLabel(transfer.cancelTitle, action: transfer.cancel)
        } else if let actionTitle = message.actionTitle, message.action != nil {
            actionLabel(actionTitle, action: onAction)
        }
    }

    private func actionLabel(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .buttonStyle(DSPressableButtonStyle())
            .type(.body2(.semibold))
            .foregroundStyle(Color.accentText)
            .padding(.vertical, .space12)
            .contentShape(Rectangle())
            .padding(.vertical, -.space12)
            .padding(.top, .space4)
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
