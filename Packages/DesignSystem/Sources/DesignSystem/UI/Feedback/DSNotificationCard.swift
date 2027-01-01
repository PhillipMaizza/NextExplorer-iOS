#if os(macOS) || os(iOS)
    import CoreModels
    import Localization
    import SwiftUI

    private enum Constants {
        static let spinnerScale: CGFloat = 0.75
    }

    private enum Metrics {
        static let width: CGFloat = 360
    }

    struct DSNotificationCard: View {
        let message: DSToastMessage
        var collapsedHeight: CGFloat?
        let onAction: () -> Void
        let onClose: () -> Void
        var onHeight: (CGFloat) -> Void = { _ in }

        private var isCloseable: Bool {
            #if os(iOS)
                message.transfer?.phase != .running
            #else
                true
            #endif
        }

        private var shape: RoundedRectangle {
            RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous)
        }

        var body: some View {
            card
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeight($0) }
                .opacity(collapsedHeight == nil ? 1 : 0)
                .frame(width: Metrics.width)
                .frame(height: collapsedHeight, alignment: .top)
                .clipped()
                .background { surface }
                .accessibilityElement(children: .contain)
        }

        private var surface: some View {
            shape
                .fill(Color.regularRaisedSurface)
                .elevation(.level4)
        }

        private var runningTransfer: DSToastMessage.Transfer? {
            message.transfer?.phase == .running ? message.transfer : nil
        }

        private var isPlain: Bool {
            runningTransfer != nil || (message.transfer == nil && message.action == nil)
        }

        private func isPercentInActions(_ transfer: DSToastMessage.Transfer) -> Bool {
            transfer.fileName == nil && message.action == nil
        }

        private var card: some View {
            VStack(alignment: .leading, spacing: .zero) {
                HStack(
                    alignment: isPlain ? .center : .firstTextBaseline,
                    spacing: message.icon == nil
                        ? .space12
                        : .space8
                ) {
                    badge
                    VStack(alignment: .leading, spacing: .space2) {
                        Text(message.sharedCardText)
                            .type(.body2(.semibold))
                            .foregroundStyle(Color.primaryDS)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier(AccessibilityIdentifiers.Toast.message)
                        if message.presentation == .standard, let detail = message.detail {
                            Text(detail)
                                .type(.body3(.regular))
                                .foregroundStyle(Color.secondaryDS)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if runningTransfer == nil {
                            actions
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if isCloseable {
                        closeButton.alignmentGuide(.firstTextBaseline) {
                            $0[VerticalAlignment.center] + DSGlyphAlignment.baselineDrop
                        }
                    }
                }
                if let transfer = runningTransfer {
                    RegularTransferStatus(
                        fileName: transfer.fileName,
                        timeLeft: transfer.timeLeft,
                        fraction: transfer.fraction,
                        tint: transfer.hasFailures ? .accent : .positive,
                        showsLabel: !isPercentInActions(transfer)
                    )
                    .padding(.top, .space12)
                    .padding(.bottom, .space12)
                    actions
                }
            }
            .padding(.horizontal, .space16)
            .padding(.vertical, .space16)
        }

        @ViewBuilder
        private var actions: some View {
            if message.actionTitle != nil && message.action != nil || message.transfer != nil {
                HStack(spacing: .space8) {
                    if let transfer = message.transfer {
                        Button(transfer.cancelTitle, action: transfer.cancel)
                            .buttonStyle(.regularDS(.outline, size: .small))
                            .accessibilityIdentifier(AccessibilityIdentifiers.Toast.cancel)
                    }
                    if message.transfer == nil, let actionTitle = message.actionTitle, message.action != nil {
                        Button(actionTitle, action: onAction)
                            .buttonStyle(.regularDS(.primary, size: .small))
                    }
                    Spacer(minLength: .zero)
                    if let transfer = runningTransfer, isPercentInActions(transfer) {
                        RegularTransferProgressLabel(timeLeft: transfer.timeLeft, fraction: transfer.fraction)
                    }
                    if message.transfer != nil, let actionTitle = message.actionTitle, message.action != nil {
                        Button(actionTitle, action: onAction)
                            .buttonStyle(.regularDS(.outline, size: .small, tone: .accent))
                    }
                }
                .padding(.top, .space16)
                .environment(\.isOnRaisedSurface, true)
            }
        }

        @ViewBuilder
        private var badge: some View {
            if let icon = message.icon {
                Text(icon)
                    .type(.body2(.semibold))
                    .foregroundStyle(message.tint)
                    .accessibilityHidden(true)
            } else {
                DSSpinner(size: .small)
                    .scaleEffect(Constants.spinnerScale)
                    .frame(width: .iconSmall * Constants.spinnerScale, height: .iconSmall * Constants.spinnerScale)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + DSGlyphAlignment.baselineDrop }
            }
        }

        private var closeButton: some View {
            DSIconButton(IconKit.close, label: L10n.Common.close, size: .mini, tint: .secondaryDS, action: onClose)
                .accessibilityIdentifier(AccessibilityIdentifiers.Toast.close)
        }
    }

    private struct DSNotificationCardPreview: View {
        let message: DSToastMessage

        var body: some View {
            DSNotificationCard(
                message: message,
                onAction: {},
                onClose: {}
            )
            .padding(.space40)
            .background(Color.regularChrome)
        }
    }

    #Preview("Success") {
        DSNotificationCardPreview(message: .success(SampleName.savedToDocuments))
    }

    #Preview("Success with detail and action") {
        DSNotificationCardPreview(message: .success(
            "Saved to Downloads",
            detail: SampleName.reportPDF,
            actionTitle: "Show in Finder"
        ) {})
    }

    #Preview("Failure with action") {
        DSNotificationCardPreview(message: .failure("Couldn't move 2 items", actionTitle: "Retry") {})
    }

    #Preview("Warning") {
        DSNotificationCardPreview(message: DSToastMessage(icon: IconKit.errorFill, text: "Unsupported file type"))
    }

    #Preview("Progress") {
        DSNotificationCardPreview(message: .progress("Compressing…"))
    }

    #Preview("Transfer") {
        DSNotificationCardPreview(message: .transfer(
            "Uploading 4 files",
            id: "uploads",
            icon: IconKit.uploadFill,
            transfer: .init(
                .init(fraction: 0.45, fileName: "brief-v2.pdf", timeLeft: "12s left"),
                cancelTitle: "Cancel all uploads",
                cancel: {}
            ),
            action: ("Show All", {})
        ))
    }

    #Preview("Light") {
        DSNotificationCardPreview(message: .success("3 items moved to the trash", actionTitle: "Open Trash") {})
            .preferredColorScheme(.light)
    }
#endif
