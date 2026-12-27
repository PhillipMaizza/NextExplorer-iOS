import CoreModels
import Localization
import SwiftUI

private enum Metrics {
    static let regularHalo: CGFloat = .size40
    static let phoneHalo: CGFloat = .size32
}

public struct DSNoticeCard: View {
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme

    let message: DSToastMessage
    let closeLabel: String
    let onAction: () -> Void
    let onClose: () -> Void

    public init(
        _ message: DSToastMessage,
        closeLabel: String = L10n.Common.close,
        onAction: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.message = message
        self.closeLabel = closeLabel
        self.onAction = onAction
        self.onClose = onClose
    }

    private var haloSize: CGFloat {
        isRegularLayout ? Metrics.regularHalo : Metrics.phoneHalo
    }

    private var icon: Image? {
        isRegularLayout ? message.icon : message.phoneIcon
    }

    public var body: some View {
        HStack(alignment: .top, spacing: .space12) {
            if isRegularLayout || message.hasSeveralLines {
                iconAndTexts(alignment: .top)
            } else {
                ViewThatFits(in: .horizontal) {
                    iconAndTexts(alignment: .center)
                    iconAndTexts(alignment: .top)
                }
            }
            if !message.isPersistent, isRegularLayout || message.transfer?.phase != .running {
                DSCloseButton(size: .small, accessibilityLabel: closeLabel, action: onClose)
                    .frame(minHeight: haloSize)
                    .accessibilityIdentifier(AccessibilityIdentifiers.Toast.close)
            }
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .background { surface }
        .environment(\.colorScheme, isRegularLayout ? colorScheme : .dark)
        .accessibilityElement(children: .contain)
    }

    private func iconAndTexts(alignment: VerticalAlignment) -> some View {
        HStack(alignment: alignment, spacing: .space12) {
            halo
            texts
        }
    }

    private var texts: some View {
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
            if !isRegularLayout, let fraction = message.transfer?.fraction {
                HStack(alignment: .firstTextBaseline, spacing: .space8) {
                    actionButton
                    Spacer(minLength: .space8)
                    percentText(fraction)
                        .type(.body3(.semibold), style: .primaryOnSurface)
                }
            } else {
                actionButton
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: haloSize, alignment: .leading)
    }

    private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: .radiusCard, style: .continuous)
        return shape.fill(Color.regularRaisedSurface)
            .overlay(shape.fill(Color.regularButtonRaised.opacity(.opacityHalf)))
            .overlay(shape.strokeBorder(Color.regularRaisedLine, lineWidth: .borderWidthHairline))
            .compositingGroup()
            .elevation(.level4, alpha: .opacityFaint)
    }

    private var halo: some View {
        Circle()
            .fill(message.cardTint.opacity(.opacityFaint))
            .regularSquare(haloSize)
            .overlay {
                if let icon {
                    icon
                        .iconFrame(.size16)
                        .foregroundStyle(message.tint)
                } else {
                    DSSpinner(size: .small)
                }
            }
            .accessibilityHidden(true)
    }

    private func transferProgress(_ transfer: DSToastMessage.Transfer) -> some View {
        HStack(spacing: .space8) {
            DSProgressBar(value: transfer.fraction)
                .padding(.vertical, .space4)
            if isRegularLayout, let fraction = transfer.fraction {
                percentLabel(1)
                    .hidden()
                    .overlay(alignment: .trailing) { percentLabel(fraction) }
            }
        }
    }

    private func percentLabel(_ fraction: Double) -> some View {
        percentText(fraction)
            .type(.caption(.regular))
            .foregroundStyle(Color.secondaryDS)
    }

    private func percentText(_ fraction: Double) -> some View {
        Text(fraction.formatted(.percent.precision(.fractionLength(0))))
            .monospacedDigit()
            .fixedSize()
    }

    @ViewBuilder
    private var actionButton: some View {
        if let transfer = message.transfer {
            actionLabel(transfer.cancelTitle, action: transfer.cancel)
                .accessibilityIdentifier(AccessibilityIdentifiers.Toast.cancel)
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
