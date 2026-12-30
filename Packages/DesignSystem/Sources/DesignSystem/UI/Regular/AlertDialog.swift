import CoreModels
import Localization
import SwiftUI

private enum Constants {
    #if os(iOS)
        static let width: CGFloat = .dialogWidthSmall
        static let buttonSize = DSButtonSize.small
    #else
        static let width: CGFloat = 280
        static let buttonSize = DSButtonSize.large
    #endif
}

public enum DialogPlacement: Equatable, Sendable {
    case sheet
    case inline(leadingInset: CGFloat)
}

public extension EnvironmentValues {
    @Entry var dialogPlacement = DialogPlacement.sheet
}

private struct DialogCard: ViewModifier {
    @Environment(\.dialogPlacement) private var placement

    func body(content: Content) -> some View {
        switch placement {
        case .sheet:
            content
            #if os(iOS)
                .fittedSheetHeight()
                .regularSheetSurface()
                .presentationSizing(.fitted)
            #endif
        case .inline:
            content
                .background(
                    Color.backgroundPrimary,
                    in: RoundedRectangle(cornerRadius: .radiusLarge, style: .continuous)
                )
                .elevation(.window)
        }
    }
}

public enum DSConfirmState: Sendable {
    case ready, disabled, preparing, loading

    var isSpinning: Bool {
        self == .preparing || self == .loading
    }
}

public struct AlertDialog<Accessory: View>: View {
    let icon: DSAlertIcon
    let title: String
    let message: String?
    let confirmTitle: String
    let cancelTitle: String?
    let neutralTitle: String?
    let isDestructive: Bool
    let confirmState: DSConfirmState
    let accessory: Accessory
    let onConfirm: () -> Void
    let onNeutral: (() -> Void)?
    let onCancel: () -> Void

    public init(
        icon: DSAlertIcon,
        title: String,
        message: String?,
        confirmTitle: String,
        cancelTitle: String? = L10n.Common.cancel,
        neutralTitle: String? = nil,
        isDestructive: Bool = true,
        confirmState: DSConfirmState = .ready,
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
        self.confirmState = confirmState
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
                .foregroundStyle(isDestructive ? Color.negative : Color.accent)
                .frame(width: .size56, height: .size56)
                .background(
                    isDestructive
                        ? Color.negative.opacity(.opacityFaint)
                        : Color.accent.opacity(.opacityTint)
                )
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
                .environment(\.fieldSize, FieldSize.stackedDialog)
                .environment(\.hasOuterFieldLabel, true)
                .multilineTextAlignment(.leading)
                .padding(.vertical, .space4)
            VStack(spacing: .space8) {
                button(
                    confirmTitle,
                    style: isDestructive ? .failure : .primary,
                    isLoading: confirmState.isSpinning,
                    action: onConfirm
                )
                .keyboardShortcut(isDestructive ? nil : .defaultAction)
                .disabled(confirmState == .disabled)
                .accessibilityIdentifier(AccessibilityIdentifiers.Alert.confirm)
                if let neutralTitle, let onNeutral {
                    button(neutralTitle, style: .secondary, action: onNeutral)
                }
                if let cancelTitle {
                    button(
                        cancelTitle,
                        style: .ghost,
                        action: onCancel
                    )
                    .keyboardShortcut(.cancelAction)
                }
            }
            .disabled(confirmState == .loading)
            .padding(.top, .space16)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, .space24)
        .padding(.horizontal, .space16)
        .frame(width: Constants.width)
        .interactiveDismissDisabled()
        .modifier(DialogCard())
    }

    private var role: DSAlertSheet.Role {
        isDestructive ? .destructive : .standard
    }

    private func button(
        _ title: String,
        style: DSButtonStyle,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.ds(style, size: Constants.buttonSize, isLoading: isLoading))
    }
}

public extension AlertDialog where Accessory == EmptyView {
    init(
        icon: DSAlertIcon,
        title: String,
        message: String?,
        confirmTitle: String,
        cancelTitle: String? = L10n.Common.cancel,
        neutralTitle: String? = nil,
        isDestructive: Bool = true,
        confirmState: DSConfirmState = .ready,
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
            confirmState: confirmState,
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
        title: "Revoke token?",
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
        title: "Sign out?",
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
        title: "Empty the trash?",
        message: "Everything in the trash is deleted for good.",
        confirmTitle: "Empty Trash",
        confirmState: .loading,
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
                DSSecureField(
                    "Archive password",
                    text: .constant("secret"),
                    error: "Incorrect password, or the archive is damaged."
                )
            }
        )
        .background(Color.regularCard)
    }
#endif
