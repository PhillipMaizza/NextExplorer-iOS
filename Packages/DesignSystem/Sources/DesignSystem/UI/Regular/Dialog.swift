import Localization
import SwiftUI

public enum FormSheetMetrics {
    public static let width: CGFloat = .dialogWidthMedium
    public static let padding: CGFloat = .space24
    public static let spacing: CGFloat = .space16
    static let messageSpacing: CGFloat = .space8
    #if os(iOS)
        public static let buttonsTop: CGFloat = .space8
        public static let bottomPadding: CGFloat = .space16
    #else
        public static let buttonsTop: CGFloat = .zero
        public static let bottomPadding: CGFloat = padding
    #endif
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
            Text(title).type(.headline4).accessibilityAddTraits(.isHeader)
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
    var isCancelEnabled = true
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
    @Environment(\.askBeforeClosing) private var askBeforeClosing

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
        isCancelEnabled: Bool = true,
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
        self.isCancelEnabled = isCancelEnabled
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
                isCancelEnabled: isCancelEnabled,
                cancelTitle: cancelTitle,
                secondaryTitle: secondaryTitle,
                onSecondary: onSecondary,
                onCancel: cancel,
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
        .dialogPadding()
        #if os(iOS)
            .frame(idealWidth: width, maxWidth: width)
        #else
            .frame(width: width)
        #endif
            .fittedSheetHeight()
            .regularSheetSurface()
            .presentationSizing(.fitted)
            .interactiveDismissDisabled(!isCancelEnabled || askBeforeClosing != nil)
    }

    private func cancel() {
        if let askBeforeClosing {
            askBeforeClosing.ask(onCancel)
        } else {
            onCancel()
        }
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
        isCancelEnabled: Bool = true,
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
            isCancelEnabled: isCancelEnabled,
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

public extension View {
    func dialogPadding() -> some View {
        padding([.horizontal, .top], FormSheetMetrics.padding)
            .padding(.bottom, FormSheetMetrics.bottomPadding)
    }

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
