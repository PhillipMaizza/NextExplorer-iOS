import CoreModels
import Localization
import SwiftUI

struct DSNoticeCard: View {
    let message: DSToastMessage
    let onAction: () -> Void
    let onClose: () -> Void

    init(_ message: DSToastMessage, onAction: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.message = message
        self.onAction = onAction
        self.onClose = onClose
    }

    var body: some View {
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
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingControl
        }
        .padding(.horizontal, .space16)
        .padding(.vertical, .space12)
        .background {
            RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
                .fill(Color.regularRaisedSurface)
                .elevation(.level4)
        }
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var trailingControl: some View {
        if let actionTitle = message.actionTitle, message.action != nil {
            Button(actionTitle, action: onAction)
                .buttonStyle(DSPressableButtonStyle())
                .type(.body2(.semibold))
                .foregroundStyle(Color.accentText)
        } else {
            DSIconButton(IconKit.close, label: L10n.Common.close, size: .mini, tint: .secondaryDS, action: onClose)
                .accessibilityIdentifier(AccessibilityIdentifiers.Toast.close)
        }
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
