import Localization
import SwiftUI

private typealias Metrics = FormSheetMetrics

/// The trailing buttons of a Mac dialog: an optional spinner and extra button, Cancel (Esc)
/// and the confirm button (Return), with any leading content such as a size estimate.
public struct DialogButtons<Leading: View>: View {
    /// `nil` hides the confirm button, for a state with nothing left to confirm.
    let confirmTitle: String?
    var isConfirmEnabled = true
    var isReturnConfirming = true
    var isWorking = false
    var isCancelEnabled = true
    var confirmIdentifier = ""
    /// `nil` hides Cancel, for a dialog whose only way out is its confirm button.
    var cancelTitle: String? = L10n.Common.cancel
    var secondaryTitle: String?
    var isSecondaryEnabled = true
    var onSecondary: () -> Void = {}
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder var leading: () -> Leading

    public init(
        confirmTitle: String?,
        isConfirmEnabled: Bool = true,
        isReturnConfirming: Bool = true,
        isWorking: Bool = false,
        isCancelEnabled: Bool = true,
        confirmIdentifier: String = "",
        cancelTitle: String? = L10n.Common.cancel,
        secondaryTitle: String? = nil,
        isSecondaryEnabled: Bool = true,
        onSecondary: @escaping () -> Void = {},
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        @ViewBuilder leading: @escaping () -> Leading
    ) {
        self.confirmTitle = confirmTitle
        self.isConfirmEnabled = isConfirmEnabled
        self.isReturnConfirming = isReturnConfirming
        self.isWorking = isWorking
        self.isCancelEnabled = isCancelEnabled
        self.confirmIdentifier = confirmIdentifier
        self.cancelTitle = cancelTitle
        self.secondaryTitle = secondaryTitle
        self.isSecondaryEnabled = isSecondaryEnabled
        self.onSecondary = onSecondary
        self.onCancel = onCancel
        self.onConfirm = onConfirm
        self.leading = leading
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: .space8) {
                leading()
                Spacer()
                secondaryButton(width: .fitting)
                cancelButton(width: .fitting)
                confirmButton(width: .fitting)
            }
            VStack(spacing: .space8) {
                leading()
                confirmButton(width: .full)
                secondaryButton(width: .full)
                cancelButton(width: .full)
            }
        }
        .padding(.top, Metrics.buttonsTop)
    }

    @ViewBuilder
    private func secondaryButton(width: DSButtonWidth) -> some View {
        if let secondaryTitle {
            Button(secondaryTitle, action: onSecondary)
                .buttonStyle(.ds(.secondary, size: Metrics.buttonSize, width: width))
                .disabled(!isSecondaryEnabled)
        }
    }

    @ViewBuilder
    private func cancelButton(width: DSButtonWidth) -> some View {
        if let cancelTitle {
            Button(cancelTitle, action: onCancel)
                .buttonStyle(.ds(.secondary, size: Metrics.buttonSize, width: width))
                .keyboardShortcut(.cancelAction)
                .disabled(!isCancelEnabled)
        }
    }

    @ViewBuilder
    private func confirmButton(width: DSButtonWidth) -> some View {
        if let confirmTitle {
            Button(confirmTitle, action: onConfirm)
                .buttonStyle(.ds(.primary, size: Metrics.buttonSize, width: width, isLoading: isWorking))
                .keyboardShortcut(isReturnConfirming ? .defaultAction : nil)
                .disabled(!isConfirmEnabled || isWorking)
                .accessibilityIdentifier(confirmIdentifier)
        }
    }
}

public extension DialogButtons where Leading == EmptyView {
    init(
        confirmTitle: String?,
        isConfirmEnabled: Bool = true,
        isWorking: Bool = false,
        isCancelEnabled: Bool = true,
        confirmIdentifier: String = "",
        cancelTitle: String? = L10n.Common.cancel,
        secondaryTitle: String? = nil,
        onSecondary: @escaping () -> Void = {},
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void
    ) {
        self.init(
            confirmTitle: confirmTitle,
            isConfirmEnabled: isConfirmEnabled,
            isWorking: isWorking,
            isCancelEnabled: isCancelEnabled,
            confirmIdentifier: confirmIdentifier,
            cancelTitle: cancelTitle,
            secondaryTitle: secondaryTitle,
            onSecondary: onSecondary,
            onCancel: onCancel,
            onConfirm: onConfirm
        ) { EmptyView() }
    }
}

#Preview("Buttons") {
    VStack(spacing: .space16) {
        DialogButtons(confirmTitle: "Move", onCancel: {}, onConfirm: {})
        DialogButtons(confirmTitle: "Save", isWorking: true, onCancel: {}, onConfirm: {})
        DialogButtons(confirmTitle: "Download", isConfirmEnabled: false, onCancel: {}, onConfirm: {}) {
            Text(verbatim: "Estimated size: 45 MB").monospacedDigit()
        }
    }
    .padding(.space16)
    .previewCanvasWidth(.sheet)
}
