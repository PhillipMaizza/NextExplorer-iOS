import CoreModels
import Localization
import SwiftUI

/// The app's confirmation prompt, presented with `.sheet(isPresented:) { DSAlertSheet(...) }`.
/// Replaces the native `.alert` for deliberate actions (sign out, discard, delete): a
/// `DSDynamicHeightSheet` card whose header icon + title and optional message sit in the
/// scrolling `content`, and whose footer stacks the confirm action on top, an optional
/// `neutralTitle` middle action, then the dismiss.
///
/// It disables interactive (swipe) dismissal: like an alert it only closes through one of
/// its own buttons, so give the presenting binding a no op setter and derive its getter from
/// feature state. Like a system alert, VoiceOver starts on the title and message, Escape
/// dismisses, and Return confirms a standard prompt (never a destructive one). While `confirmState` is `.loading` every
/// control but the confirm spinner
/// locks. `closeAccessibilityLabel` / `dismissTitle` default to English; localized call sites
/// pass their own `L10n` strings so DesignSystem stays free of an app copy dependency.
public struct DSAlertSheet: View {
    /// Standard prompts tile the header icon in the accent and confirm in `.primary`;
    /// `.destructive` tiles it in `.negative` and confirms in `.failure`. The title stays primary.
    public enum Role: Sendable {
        case standard
        case destructive
        case reversible
        case destructiveEitherWay

        func headerTone(for icon: DSAlertIcon) -> EmptyGuideTile.Tone {
            switch icon {
            case .warning: warningTone
            case .failure: .negative
            case .shareLink: .accent
            case .delete, .signOut, .switchAccount, .shield, .drive, .home, .unfavorite, .restore, .rename,
                 .download, .offline, .lock, .camera: actionTone
            }
        }

        private var warningTone: EmptyGuideTile.Tone {
            switch self {
            case .standard, .reversible: .accent
            case .destructive, .destructiveEitherWay: .negative
            }
        }

        private var actionTone: EmptyGuideTile.Tone {
            switch self {
            case .standard: .accent
            case .destructive, .reversible, .destructiveEitherWay: .negative
            }
        }

        var confirmStyle: DSButtonStyle {
            switch self {
            case .destructive, .destructiveEitherWay: .failure
            case .standard, .reversible: .primary
            }
        }

        var neutralRole: ButtonRole? {
            switch self {
            case .reversible, .destructiveEitherWay: .destructive
            case .standard, .destructive: nil
            }
        }

        var confirmShortcut: KeyboardShortcut? {
            switch self {
            case .standard: .defaultAction
            case .destructive, .reversible, .destructiveEitherWay: nil
            }
        }
    }

    let icon: DSAlertIcon
    let title: String
    let message: String?
    let code: String?
    let confirmTitle: String
    let dismissTitle: String?
    let neutralTitle: String?
    let role: Role
    let confirmState: DSConfirmState
    let isDismissedByTappingOutside: Bool
    private let closeAccessibilityLabel: String
    let onConfirm: () -> Void
    let onNeutral: (() -> Void)?
    let onDismiss: () -> Void
    @AccessibilityFocusState private var isPromptFocused: Bool

    public init(
        icon: DSAlertIcon,
        title: String,
        message: String? = nil,
        code: String? = nil,
        confirmTitle: String,
        dismissTitle: String? = L10n.Common.cancel,
        neutralTitle: String? = nil,
        role: Role = .standard,
        confirmState: DSConfirmState = .ready,
        isDismissedByTappingOutside: Bool = false,
        closeAccessibilityLabel: String = L10n.Common.close,
        onConfirm: @escaping () -> Void,
        onNeutral: (() -> Void)? = nil,
        onDismiss: @escaping () -> Void
    ) {
        self.icon = icon
        self.title = title
        self.message = message
        self.code = code
        self.confirmTitle = confirmTitle
        self.dismissTitle = dismissTitle
        self.neutralTitle = neutralTitle
        self.role = role
        self.confirmState = confirmState
        self.isDismissedByTappingOutside = isDismissedByTappingOutside
        self.closeAccessibilityLabel = closeAccessibilityLabel
        self.onConfirm = onConfirm
        self.onNeutral = onNeutral
        self.onDismiss = onDismiss
    }

    private var isQuestion: Bool {
        dismissTitle != nil || neutralTitle != nil
    }

    public var body: some View {
        DSDynamicHeightSheet(maxHeightFraction: DSSheetHeight.tallFraction, isResizable: false) {
            VStack(alignment: .leading, spacing: .space16) {
                DSSheetHeader(
                    icon: icon.image,
                    tone: role.headerTone(for: icon),
                    closeAccessibilityLabel: closeAccessibilityLabel,
                    onClose: dismissTitle == nil ? onDismiss : nil
                )
                // While the confirm action runs, its spinner is the only live control: the
                // close chip locks so the prompt can't be dismissed out from under the work.
                .disabled(confirmState == .loading)

                prompt
                if let code {
                    CopyField(code) { PlatformPasteboard.copy(code) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.space24)
        } footer: {
            if isQuestion {
                DSSheetFooter {
                    VStack(spacing: .space12) {
                        Button(confirmTitle, action: onConfirm)
                            .buttonStyle(.ds(role.confirmStyle, width: .full, isLoading: confirmState.isSpinning))
                            .accessibilityIdentifier(AccessibilityIdentifiers.Alert.confirm)
                            // As a system alert: Return takes the safe default, never a destructive action.
                            .keyboardShortcut(role.confirmShortcut)
                        if let neutralTitle, let onNeutral {
                            Button(neutralTitle, role: role.neutralRole, action: onNeutral)
                                .buttonStyle(.ds(.secondary, width: .full))
                                .disabled(confirmState == .loading)
                        }
                        if let dismissTitle {
                            Button(dismissTitle, action: onDismiss)
                                .buttonStyle(.ds(.ghost, width: .full))
                                .keyboardShortcut(.cancelAction)
                                .disabled(confirmState == .loading)
                        }
                    }
                }
            }
        }
        .interactiveDismissDisabled(!isDismissedByTappingOutside)
        .task { isPromptFocused = true }
    }

    /// The title and message read as one, first, the way VoiceOver opens a system alert.
    private var prompt: some View {
        VStack(alignment: .leading, spacing: .space8) {
            Text(title)
                .type(.headline3)
                .foregroundStyle(Color.primaryDS)
                .fixedSize(horizontal: false, vertical: true)

            if let message {
                Text(message)
                    .type(.body2(.regular), style: .secondary)
                    .lineSpacing(.space4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($isPromptFocused)
    }
}

#Preview("Standard") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DSAlertSheet(
            icon: .signOut,
            title: "Sign out?",
            message: "You'll need to sign in again to access your files.",
            confirmTitle: "Log Out",
            onConfirm: {},
            onDismiss: {}
        )
    }
}

#Preview("Destructive") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DSAlertSheet(
            icon: .delete,
            title: "Delete “vacation.jpg”?",
            message: "This can't be undone.",
            confirmTitle: "Delete",
            role: .destructive,
            onConfirm: {},
            onDismiss: {}
        )
    }
}

#Preview("Three actions") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DSAlertSheet(
            icon: .warning,
            title: "Replace items?",
            message: "\"report.pdf\" already exists in this folder.",
            confirmTitle: "Replace",
            neutralTitle: "Keep Both",
            role: .destructive,
            onConfirm: {},
            onNeutral: {},
            onDismiss: {}
        )
    }
}

#Preview("Loading") {
    Color.clear.sheet(isPresented: .constant(true)) {
        DSAlertSheet(
            icon: .signOut,
            title: "Sign out?",
            message: "You'll need to sign in again to access your files.",
            confirmTitle: "Log Out",
            confirmState: .loading,
            onConfirm: {},
            onDismiss: {}
        )
    }
}
