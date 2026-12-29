import Localization
import SwiftUI

public enum FormSheetMetrics {
    public static let width: CGFloat = .dialogWidthMedium
    static let padding: CGFloat = .space24
    public static let spacing: CGFloat = .space16
    static let messageSpacing: CGFloat = .space8
    static let successBadgeSize: CGFloat = .size32
    #if os(iOS)
        public static let buttonSize = DSButtonSize.large
    #else
        public static let buttonSize = DSButtonSize.medium
    #endif
}

private typealias Metrics = FormSheetMetrics

public struct DialogHeading: View {
    let title: String
    let message: String?

    public init(title: String, message: String?) {
        self.title = title
        self.message = message
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Metrics.messageSpacing) {
            Text(title).type(.headline4)
            if let message {
                Text(message)
                    .type(.body2(.regular), style: .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A native Mac sheet around a form: its title, the labeled fields, any error, then Cancel
/// (Esc) and the confirm button (Return) at the trailing edge.
public struct FormSheet<Content: View, Below: View>: View {
    let title: String
    /// Explanatory text under the title, across the full width of the sheet.
    var message: String?
    var titleAccessory: AnyView?
    let confirmTitle: String
    var isConfirmEnabled = true
    var phase = FormSheetPhase.editing
    var errorMessage: String?
    var onRetry: (() -> Void)?
    /// `nil` hides Cancel, for a sheet whose only way out is its confirm button.
    var cancelTitle: String? = L10n.Common.cancel
    /// An extra button left of Cancel, such as "View in Shared".
    var secondaryTitle: String?
    var onSecondary: () -> Void = {}
    var footnote: String?
    var destructiveTitle: String?
    var onDestructive: () -> Void = {}
    var width: CGFloat = Metrics.width
    var layout = FormSheetLayout.platformDefault
    let onCancel: () -> Void
    let onConfirm: () -> Void
    @ViewBuilder let content: () -> Content
    @ViewBuilder let below: () -> Below

    public init(
        title: String,
        message: String? = nil,
        titleAccessory: AnyView? = nil,
        confirmTitle: String,
        isConfirmEnabled: Bool = true,
        phase: FormSheetPhase = .editing,
        errorMessage: String? = nil,
        onRetry: (() -> Void)? = nil,
        cancelTitle: String? = L10n.Common.cancel,
        secondaryTitle: String? = nil,
        onSecondary: @escaping () -> Void = {},
        footnote: String? = nil,
        destructiveTitle: String? = nil,
        onDestructive: @escaping () -> Void = {},
        width: CGFloat = FormSheetMetrics.width,
        layout: FormSheetLayout = .platformDefault,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder below: @escaping () -> Below
    ) {
        self.title = title
        self.message = message
        self.titleAccessory = titleAccessory
        self.confirmTitle = confirmTitle
        self.isConfirmEnabled = isConfirmEnabled
        self.phase = phase
        self.errorMessage = errorMessage
        self.onRetry = onRetry
        self.cancelTitle = cancelTitle
        self.secondaryTitle = secondaryTitle
        self.onSecondary = onSecondary
        self.footnote = footnote
        self.destructiveTitle = destructiveTitle
        self.onDestructive = onDestructive
        self.width = width
        self.layout = layout
        self.onCancel = onCancel
        self.onConfirm = onConfirm
        self.content = content
        self.below = below
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Metrics.spacing) {
            HStack(spacing: .space12) {
                if phase.isSuccess {
                    IconKit.checkmark
                        .fontWeight(.bold)
                        .foregroundStyle(Color.white)
                        .frame(width: Metrics.successBadgeSize, height: Metrics.successBadgeSize)
                        .background(Circle().fill(Color.positive))
                        .regularDialogPop()
                        .accessibilityHidden(true)
                }
                if let titleAccessory {
                    titleAccessory
                }
                DialogHeading(title: title, message: message)
            }
            .animation(DSMotion.pop, value: phase.isSuccess)
            FormSheetFields(layout: layout, content: content)
            below()
            DSFieldError(message: errorMessage, onRetry: onRetry)
            DialogButtons(
                confirmTitle: confirmTitle,
                isConfirmEnabled: isConfirmEnabled,
                isWorking: phase.isWorking,
                cancelTitle: cancelTitle,
                secondaryTitle: secondaryTitle,
                onSecondary: onSecondary,
                onCancel: onCancel,
                onConfirm: onConfirm
            ) {
                if let destructiveTitle {
                    Button(destructiveTitle, role: .destructive, action: onDestructive)
                        .buttonStyle(.ds(.secondary, size: Metrics.buttonSize))
                }
                if let footnote {
                    Text(footnote)
                        .type(.body3(.regular), style: .secondary)
                        .monospacedDigit()
                }
            }
        }
        .padding(Metrics.padding)
        .frame(width: width)
        .fittedSheetHeight()
        .regularSheetSurface()
        .presentationSizing(.fitted)
    }
}

public extension FormSheet where Below == EmptyView {
    init(
        title: String,
        message: String? = nil,
        confirmTitle: String,
        isConfirmEnabled: Bool = true,
        phase: FormSheetPhase = .editing,
        errorMessage: String? = nil,
        onRetry: (() -> Void)? = nil,
        cancelTitle: String? = L10n.Common.cancel,
        secondaryTitle: String? = nil,
        onSecondary: @escaping () -> Void = {},
        footnote: String? = nil,
        destructiveTitle: String? = nil,
        onDestructive: @escaping () -> Void = {},
        width: CGFloat = FormSheetMetrics.width,
        layout: FormSheetLayout = .platformDefault,
        onCancel: @escaping () -> Void,
        onConfirm: @escaping () -> Void,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            message: message,
            confirmTitle: confirmTitle,
            isConfirmEnabled: isConfirmEnabled,
            phase: phase,
            errorMessage: errorMessage,
            onRetry: onRetry,
            cancelTitle: cancelTitle,
            secondaryTitle: secondaryTitle,
            onSecondary: onSecondary,
            footnote: footnote,
            destructiveTitle: destructiveTitle,
            onDestructive: onDestructive,
            width: width,
            layout: layout,
            onCancel: onCancel,
            onConfirm: onConfirm,
            content: content,
            below: { EmptyView() }
        )
    }
}

/// A field with its error underneath, for the rows of a `FormSheet`.
public struct DSFieldError: View {
    let message: String?
    let onRetry: (() -> Void)?

    public init(message: String?, onRetry: (() -> Void)? = nil) {
        self.message = message
        self.onRetry = onRetry
    }

    public var body: some View {
        if let message {
            DSNote(message, kind: .error, actionTitle: onRetry == nil ? nil : L10n.Common.retry, action: onRetry ?? {})
                .padding(.top, .space8)
                .contentTransition(.opacity)
                .animation(DSMotion.stateFade, value: message)
                .regularDialogReveal()
        }
    }
}

public extension View {
    func regularDialogReveal() -> some View {
        transition(.opacity.animation(DSMotion.stateFade))
    }

    func regularDialogPop() -> some View {
        modifier(DialogPop())
    }
}

private struct DialogPop: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
    }
}

/// The trailing buttons of a Mac dialog: an optional spinner and extra button, Cancel (Esc)
/// and the confirm button (Return), with any leading content such as a size estimate.
public struct DialogButtons<Leading: View>: View {
    /// `nil` hides the confirm button, for a state with nothing left to confirm.
    let confirmTitle: String?
    var isConfirmEnabled = true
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
                .keyboardShortcut(.defaultAction)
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

#Preview("Form sheet") {
    FormSheet(title: "Create User", confirmTitle: "Create User", onCancel: {}, onConfirm: {}) {
        TextField("Email:", text: .constant(""))
        SecureField("Password:", text: .constant(""))
    }
}

#Preview("Heading") {
    VStack(alignment: .leading, spacing: .space16) {
        DialogHeading(title: "Two factor authentication", message: "Scan the code with your authenticator app.")
        DialogHeading(title: "Rename", message: nil)
    }
    .padding(.space24)
    .frame(width: FormSheetMetrics.width)
}
