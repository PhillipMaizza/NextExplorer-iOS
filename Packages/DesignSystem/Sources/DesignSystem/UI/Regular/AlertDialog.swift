import CoreModels
import Localization
import SwiftUI

private enum Constants {
    static let width: CGFloat = 280
}

public struct AlertDialog<Accessory: View>: View {
    let icon: DSAlertIcon
    let title: String
    let message: String?
    let confirmTitle: String
    let cancelTitle: String
    let neutralTitle: String?
    let isDestructive: Bool
    let isConfirmLoading: Bool
    let isConfirmDisabled: Bool
    let accessory: Accessory
    let onConfirm: () -> Void
    let onNeutral: (() -> Void)?
    let onCancel: () -> Void
    var dismissStyleOverride: DSButtonStyle?

    public func quietDismiss() -> Self {
        var copy = self
        copy.dismissStyleOverride = .ghost
        return copy
    }

    public init(
        icon: DSAlertIcon,
        title: String,
        message: String?,
        confirmTitle: String,
        cancelTitle: String = L10n.Common.cancel,
        neutralTitle: String? = nil,
        isDestructive: Bool = true,
        isConfirmLoading: Bool = false,
        isConfirmDisabled: Bool = false,
        onConfirm: @escaping () -> Void,
        onNeutral: (() -> Void)? = nil,
        onCancel: @escaping () -> Void,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.confirmTitle = confirmTitle
        self.cancelTitle = cancelTitle
        self.neutralTitle = neutralTitle
        self.isDestructive = isDestructive
        self.isConfirmLoading = isConfirmLoading
        self.isConfirmDisabled = isConfirmDisabled
        self.accessory = accessory()
        self.onConfirm = onConfirm
        self.onNeutral = onNeutral
        self.onCancel = onCancel
    }

    public var body: some View {
        VStack(spacing: .space8) {
            icon.image
                .resizable()
                .scaledToFit()
                .frame(width: .size24, height: .size24)
                .foregroundStyle(isDestructive ? Color.regularTagRed : Color.regularTagBlue)
                .frame(width: .size56, height: .size56)
                .background(isDestructive ? Color.regularTagRedFill : Color.regularTagBlueFill)
                .clipShape(RoundedRectangle(cornerRadius: .radiusMedium, style: .continuous))
                .padding(.bottom, .space4)
                .accessibilityHidden(true)
            Text(title)
                .type(.body2(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let message {
                Text(message)
                    .type(.body3(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            accessory
                .multilineTextAlignment(.leading)
                .padding(.top, .space4)
            VStack(spacing: .space8) {
                Button(action: onConfirm) {
                    ZStack {
                        Text(confirmTitle).opacity(isConfirmLoading ? 0 : 1)
                        if isConfirmLoading {
                            DSSpinner(size: .small, color: isDestructive ? .white : .black)
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: .size32)
                }
                .buttonStyle(.regularDS(isDestructive ? .failure : .primary, size: .small))
                .keyboardShortcut(isDestructive ? nil : .defaultAction)
                .disabled(isConfirmDisabled)
                .accessibilityIdentifier(AccessibilityIdentifiers.Alert.confirm)
                if let neutralTitle, let onNeutral {
                    button(neutralTitle, style: role.neutralStyle, action: onNeutral)
                }
                button(
                    cancelTitle,
                    style: dismissStyleOverride ?? role.dismissStyle(hasNeutralAction: neutralTitle != nil),
                    action: onCancel
                )
                .keyboardShortcut(.cancelAction)
            }
            .disabled(isConfirmLoading)
            .padding(.top, .space8)
        }
        .multilineTextAlignment(.center)
        .padding(.top, .space24)
        .padding(.horizontal, .space16)
        .padding(.bottom, .space16)
        .frame(width: Constants.width)
        .interactiveDismissDisabled()
        #if os(iOS)
            .fittedSheetHeight()
            .regularSheetSurface()
            .presentationSizing(.fitted)
        #endif
    }

    private var role: DSAlertSheet.Role {
        isDestructive ? .destructive : .standard
    }

    private func button(_ title: String, style: DSButtonStyle, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity, minHeight: .size32)
        }
        .buttonStyle(.regularDS(style, size: .small))
    }
}

public extension AlertDialog where Accessory == EmptyView {
    init(
        icon: DSAlertIcon,
        title: String,
        message: String?,
        confirmTitle: String,
        cancelTitle: String = L10n.Common.cancel,
        neutralTitle: String? = nil,
        isDestructive: Bool = true,
        isConfirmLoading: Bool = false,
        onConfirm: @escaping () -> Void,
        onNeutral: (() -> Void)? = nil,
        onCancel: @escaping () -> Void
    ) {
        self.init(
            icon: icon,
            title: title,
            message: message,
            confirmTitle: confirmTitle,
            cancelTitle: cancelTitle,
            neutralTitle: neutralTitle,
            isDestructive: isDestructive,
            isConfirmLoading: isConfirmLoading,
            onConfirm: onConfirm,
            onNeutral: onNeutral,
            onCancel: onCancel,
            accessory: { EmptyView() }
        )
    }
}

#Preview("Alert") {
    AlertDialog(
        icon: .delete,
        title: "Revoke Token?",
        message: "Anything using \"home automation\" will stop working right away. This can't be undone.",
        confirmTitle: "Revoke",
        onConfirm: {},
        onCancel: {}
    )
    .background(Color.regularCard)
}

#Preview("Alert with a third choice") {
    AlertDialog(
        icon: .signOut,
        title: "Sign Out?",
        message: nil,
        confirmTitle: "Sign Out",
        neutralTitle: "Sign Out and Keep Offline Files",
        onConfirm: {},
        onNeutral: {},
        onCancel: {}
    )
    .background(Color.regularCard)
}

#Preview("Alert working") {
    AlertDialog(
        icon: .delete,
        title: "Empty the Trash?",
        message: "Everything in the trash is deleted for good.",
        confirmTitle: "Empty Trash",
        isConfirmLoading: true,
        onConfirm: {},
        onCancel: {}
    )
    .background(Color.regularCard)
}

#if os(macOS)
    #Preview("Alert with a field") {
        AlertDialog(
            icon: .lock,
            title: "Password required",
            message: "This archive is protected. Enter its password to extract it.",
            confirmTitle: "Extract",
            isDestructive: false,
            onConfirm: {},
            onCancel: {},
            accessory: {
                VStack(alignment: .leading, spacing: .space4) {
                    DSSecureField("Archive password", text: .constant("secret"), isInvalid: true)
                    Text("Incorrect password, or the archive is damaged.")
                        .type(.caption(.regular), style: .error)
                }
            }
        )
        .background(Color.regularCard)
    }
#endif
