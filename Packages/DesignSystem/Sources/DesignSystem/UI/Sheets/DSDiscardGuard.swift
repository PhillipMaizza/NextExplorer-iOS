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
    func dsDiscardGuard(isDirty: Bool, canSave: Bool, onSave: @escaping () -> Void) -> some View {
        modifier(DSDiscardGuard(isDirty: isDirty, canSave: canSave, onSave: onSave))
    }
}

public extension DSAlertSheet {
    static func unsavedChanges(
        canSave: Bool = true,
        onSave: @escaping () -> Void = {},
        onDiscard: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) -> DSAlertSheet {
        DSAlertSheet(
            icon: canSave ? .rename : .warning,
            title: canSave ? L10n.Dialog.saveChangesTitle : L10n.EditShare.discardTitle,
            message: L10n.TextPreview.unsavedMessage,
            confirmTitle: canSave ? L10n.Common.save : L10n.EditShare.discard,
            neutralTitle: canSave ? L10n.TextPreview.dontSave : nil,
            role: canSave ? .standard : .destructive,
            onConfirm: canSave ? onSave : onDiscard,
            onNeutral: canSave ? onDiscard : nil,
            onDismiss: onCancel
        )
    }
}

private struct DSDiscardGuard: ViewModifier {
    let isDirty: Bool
    let canSave: Bool
    let onSave: () -> Void
    @State private var pendingClose: (() -> Void)?

    func body(content: Content) -> some View {
        content
            .environment(\.askBeforeClosing, isDirty ? DSCloseQuestion { pendingClose = $0 } : nil)
            .preference(key: DSKeepsSheetOpen.self, value: isDirty)
            .interactiveDismissDisabled(isDirty)
            .dsAlert(isPresented: .constant(pendingClose != nil)) {
                .unsavedChanges(
                    canSave: canSave,
                    onSave: {
                        pendingClose = nil
                        onSave()
                    },
                    onDiscard: {
                        let close = pendingClose
                        pendingClose = nil
                        close?()
                    },
                    onCancel: { pendingClose = nil }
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
        .dsDiscardGuard(isDirty: !text.isEmpty, canSave: true, onSave: {})
    }
}
