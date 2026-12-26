import Localization
import SwiftUI

extension EnvironmentValues {
    @Entry var askBeforeClosing: DSCloseQuestion?
}

struct DSCloseQuestion {
    let ask: (_ close: @escaping () -> Void) -> Void
}

struct DSKeepsSheetOpen: PreferenceKey {
    static let defaultValue = false

    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

public extension View {
    func dsDiscardGuard(isDirty: Bool) -> some View {
        modifier(DSDiscardGuard(isDirty: isDirty))
    }
}

private struct DSDiscardGuard: ViewModifier {
    let isDirty: Bool
    @State private var pendingClose: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .environment(\.askBeforeClosing, isDirty ? DSCloseQuestion { pendingClose = $0 } : nil)
            .preference(key: DSKeepsSheetOpen.self, value: isDirty)
            .interactiveDismissDisabled(isDirty)
            .dsAlert(isPresented: .constant(pendingClose != nil)) {
                DSAlertSheet(
                    icon: .warning,
                    title: L10n.EditShare.discardTitle,
                    confirmTitle: L10n.EditShare.discard,
                    dismissTitle: L10n.EditShare.keepEditing,
                    role: .destructive,
                    onConfirm: {
                        let close = pendingClose
                        pendingClose = nil
                        close?()
                    },
                    onDismiss: { pendingClose = nil }
                )
            }
    }
}

#Preview {
    @Previewable @State var text = "Holiday photos"
    Color.clear.dsSheet(isPresented: .constant(true)) {
        DSDynamicHeightSheet {
            VStack(spacing: .space24) {
                DSSheetHeader(icon: IconKit.link, title: "Create share link", onClose: {})
                DSTextField("Name", text: $text)
            }
            .padding(.space24)
        }
        .dsDiscardGuard(isDirty: !text.isEmpty)
    }
}
