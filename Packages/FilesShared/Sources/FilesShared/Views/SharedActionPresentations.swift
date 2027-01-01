import ComposableArchitecture
import DesignSystem
import FilesShareLinks
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

/// Delete for a share, plus Edit as a dialog in the regular layout, presented over whatever started
/// them so they stack on top: the detail sheet on iPhone, the table on iPad and the Mac. Only one
/// surface applies it at a time. On iPhone Edit is a page the share page pushes instead.
struct SharedActionPresentations: ViewModifier {
    @Bindable var store: StoreOf<SharedFeature>
    @Binding var toast: DSToastMessage?
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var deleteConfirmationBinding: Binding<Bool> {
        // The alert is dismiss disabled and only closes through one of `DSAlertSheet`'s own
        // buttons, each of which drives the reducer directly. This keeps SwiftUI from firing a
        // stray dismiss action into a torn down presentation.
        .shown(store.deleteConfirmationShare != nil)
    }

    private var editSheetStore: Binding<StoreOf<EditShareFeature>?> {
        Binding(
            get: {
                isRegularLayout && store.edit?.presentation == .sheet
                    ? store.scope(state: \.edit, action: \.edit.presented)
                    : nil
            },
            set: { newValue in
                if newValue == nil, store.edit?.presentation == .sheet {
                    store.send(.edit(.dismiss))
                }
            }
        )
    }

    func body(content: Content) -> some View {
        content
            .dsSheet(item: editSheetStore) { editStore in
                EditShareDialog(store: editStore)
            }
            .dsAlert(isPresented: deleteConfirmationBinding) {
                DSAlertSheet(
                    icon: .delete,
                    title: L10n.Shared.deleteNamedTitle(
                        store.deleteConfirmationShare?.trimmedLabel ?? store.deleteConfirmationShare?.displayName ?? ""
                    ),
                    message: L10n.Shared.deleteMessage,
                    confirmTitle: L10n.Common.delete,
                    dismissTitle: L10n.Dialog.keepLink,
                    role: .destructive,
                    onConfirm: { store.send(.deleteConfirmed) },
                    onDismiss: { store.send(.deleteCancelled) }
                )
            }
            .sharedActionToast(store: store, toast: $toast)
    }
}

extension View {
    /// Shows a failed delete or refresh as a red toast, or a saved edit as a green one, once, then
    /// clears it so the same outcome toasts again. `isActive` keeps a covered surface from toasting
    /// under the one on top.
    func sharedActionToast(
        store: StoreOf<SharedFeature>,
        toast: Binding<DSToastMessage?>,
        isActive: Bool = true
    ) -> some View {
        onChange(of: store.actionErrorMessage) { _, message in
            guard isActive, let message else { return }
            toast.wrappedValue = .failure(message: message)
            store.send(.actionToastShown)
        }
        .onChange(of: store.actionSuccessMessage) { _, message in
            guard isActive, let message else { return }
            toast.wrappedValue = .success(message)
            store.send(.actionToastShown)
        }
    }
}
