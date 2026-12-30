import SwiftUI

public extension View {
    func dsAlert(
        isPresented: Binding<Bool>,
        placement: DialogPlacement = .sheet,
        alert: @escaping () -> DSAlertSheet
    ) -> some View {
        modifier(DSAlertModifier(isPresented: isPresented, placement: placement, alert: alert))
    }

    func dsAlert(
        isShown: Bool,
        placement: DialogPlacement = .sheet,
        alert: @escaping () -> DSAlertSheet
    ) -> some View {
        dsAlert(isPresented: .constant(isShown), placement: placement, alert: alert)
    }
}

private struct DSAlertModifier: ViewModifier {
    let isPresented: Binding<Bool>
    let placement: DialogPlacement
    let alert: () -> DSAlertSheet
    @Environment(\.isRegularLayout) private var isRegularLayout
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if !isRegularLayout {
            content.dsSheet(isPresented: isPresented, content: alert)
        } else if case let .inline(leadingInset) = placement {
            content
                .disabled(isPresented.wrappedValue)
                .accessibilityHidden(isPresented.wrappedValue)
                .overlay { inlineDialog(leadingInset: leadingInset) }
                .animation(DSMotion.stateFade, value: isPresented.wrappedValue)
        } else {
            content.sheet(isPresented: isPresented) {
                dialog(alert())
            }
        }
    }

    @ViewBuilder
    private func inlineDialog(leadingInset: CGFloat) -> some View {
        if isPresented.wrappedValue {
            ZStack {
                Color.black.opacity(colorScheme == .dark ? .opacityDim : .opacitySelection).ignoresSafeArea()
                dialog(alert())
                    .environment(\.dialogPlacement, placement)
                    .padding(.leading, leadingInset)
            }
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .transition(.opacity)
        }
    }

    private func dialog(_ sheet: DSAlertSheet) -> some View {
        AlertDialog(
            icon: sheet.icon,
            title: sheet.title,
            message: sheet.message,
            confirmTitle: sheet.confirmTitle,
            cancelTitle: sheet.dismissTitle,
            neutralTitle: sheet.neutralTitle,
            isDestructive: sheet.role.confirmStyle == .failure,
            confirmState: sheet.confirmState,
            onConfirm: { closing(after: sheet.onConfirm) },
            onNeutral: sheet.onNeutral.map { action in { closing(after: action) } },
            onCancel: { closing(after: sheet.onDismiss) },
            accessory: {
                if let code = sheet.code {
                    CopyField(code) { PlatformPasteboard.copy(code) }
                }
            }
        )
    }

    private func closing(after action: () -> Void) {
        action()
        isPresented.wrappedValue = false
    }
}

#Preview {
    Color.clear
        .previewCanvas(.dialog)
        .dsAlert(isPresented: .constant(true)) {
            DSAlertSheet(
                icon: .delete,
                title: "Delete “report.pdf”?",
                message: "This cannot be undone.",
                confirmTitle: "Delete",
                dismissTitle: "Cancel",
                role: .destructive,
                closeAccessibilityLabel: "Close",
                onConfirm: {},
                onDismiss: {}
            )
        }
}
