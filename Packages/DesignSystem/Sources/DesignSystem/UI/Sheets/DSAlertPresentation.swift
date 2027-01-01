import SwiftUI

public extension View {
    func dsAlert(isPresented: Binding<Bool>, alert: @escaping () -> DSAlertSheet) -> some View {
        modifier(DSAlertModifier(isPresented: isPresented, alert: alert))
    }

    func dsAlert(isShown: Bool, alert: @escaping () -> DSAlertSheet) -> some View {
        dsAlert(isPresented: .constant(isShown), alert: alert)
    }
}

private struct DSAlertModifier: ViewModifier {
    let isPresented: Binding<Bool>
    let alert: () -> DSAlertSheet
    @Environment(\.isRegularLayout) private var isRegularLayout

    func body(content: Content) -> some View {
        if isRegularLayout {
            content.sheet(isPresented: isPresented) {
                dialog(alert())
            }
        } else {
            content.dsSheet(isPresented: isPresented, content: alert)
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
