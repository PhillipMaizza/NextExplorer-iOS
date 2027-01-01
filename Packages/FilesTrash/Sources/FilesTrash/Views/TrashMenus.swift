import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

struct TrashItemMenu: View {
    let item: TrashItem
    let store: StoreOf<TrashFeature>

    var body: some View {
        if let history = TrashRowText.history(item) {
            Section(history) { actions }
        } else {
            actions
        }
    }

    @ViewBuilder
    private var actions: some View {
        if item.isAvailable {
            MenuAction(L10n.Trash.restore, MenuIcon.restore.image) { store.send(.restoreButtonTapped([item])) }
            MenuAction(L10n.Trash.restoreTo, MenuIcon.restoreTo.image) { store.send(.restoreToButtonTapped([item])) }
            if item.openPath != nil {
                MenuAction(L10n.Trash.openLocation, MenuIcon.openLocation.image) {
                    store.send(.openLocationButtonTapped(item))
                }
            }
            Divider()
            RemovableMenuButton(title: L10n.Trash.deletePermanently, icon: MenuIcon.delete.image, isRemoval: true) {
                store.send(.deletePermanentlyButtonTapped([item]))
            }
        } else {
            // Its volume is gone: an administrator may drop the record; the server refuses anyone else.
            RemovableMenuButton(title: L10n.Trash.deletePermanently, icon: MenuIcon.delete.image, isRemoval: true) {
                store.send(.forgetButtonTapped(item))
            }
        }
    }
}

@MainActor
extension BrowseQuickAction {
    /// A trashed item's swipe, drawn as Browse draws its own: delete for good in red, restore in the
    /// accent. Nothing while selecting, or for an item whose volume is gone.
    static func trashActions(for item: TrashItem, store: StoreOf<TrashFeature>) -> [BrowseQuickAction] {
        guard !store.isSelecting, item.isAvailable else { return [] }
        return [
            BrowseQuickAction(
                title: L10n.Trash.deletePermanently,
                icon: MenuIcon.delete.image,
                tint: .negative,
                isEnabled: !store.isBusy,
                perform: { store.send(.deletePermanentlyButtonTapped([item])) }
            ),
            BrowseQuickAction(
                title: L10n.Trash.restore,
                icon: MenuIcon.restore.image,
                tint: .accent,
                isEnabled: !store.isBusy,
                perform: { store.send(.restoreButtonTapped([item])) }
            ),
        ]
    }
}

#if os(iOS)
    enum TrashSelectionPanel {
        static func actions(
            isEnabled: Bool,
            canRestore: Bool,
            onRestore: @escaping () -> Void,
            onRestoreTo: @escaping () -> Void,
            onDelete: (() -> Void)?
        ) -> [DSPanelAction] {
            let restore = [
                DSPanelAction(
                    L10n.Trash.restore,
                    icon: MenuIcon.restore.image,
                    isEnabled: isEnabled && canRestore,
                    trigger: .run(onRestore)
                ),
                DSPanelAction(
                    L10n.Trash.restoreTo,
                    icon: MenuIcon.restoreTo.image,
                    isEnabled: isEnabled && canRestore,
                    trigger: .run(onRestoreTo)
                ),
            ]
            guard let onDelete else { return restore }
            return restore + [DSPanelAction(
                L10n.Common.delete,
                accessibilityTitle: L10n.Trash.deletePermanently,
                icon: MenuIcon.delete.image,
                role: .destructive,
                isEnabled: isEnabled,
                trigger: .run(onDelete)
            )]
        }
    }
#endif

/// The confirmations of Delete Permanently and Empty Trash.
@MainActor
enum TrashConfirmation {
    static func alert(
        _ confirmation: TrashFeature.Confirmation?,
        isRunning: Bool,
        onConfirm: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) -> DSAlertSheet {
        let kind = confirmation ?? .purge([])
        return DSAlertSheet(
            icon: .delete,
            title: kind.title,
            message: kind.message,
            confirmTitle: kind.confirmTitle,
            role: .destructive,
            confirmState: isRunning ? .loading : .ready,
            onConfirm: onConfirm,
            onDismiss: onDismiss
        )
    }
}

#Preview("Item menu") {
    List {
        Text(TrashPreviewData.items[0].name)
            .contextMenu { TrashItemMenu(item: TrashPreviewData.items[0], store: TrashPreviewData.trash()) }
        Text(TrashPreviewData.items[2].name)
            .contextMenu { TrashItemMenu(item: TrashPreviewData.items[2], store: TrashPreviewData.trash()) }
    }
}

#Preview("Delete confirmation") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TrashConfirmation.alert(.purge(TrashPreviewData.items), isRunning: false, onConfirm: {}, onDismiss: {})
    }
}

#Preview("Empty Trash running") {
    Color.clear.sheet(isPresented: .constant(true)) {
        TrashConfirmation.alert(.empty(TrashPreviewData.items), isRunning: true, onConfirm: {}, onDismiss: {})
    }
}
