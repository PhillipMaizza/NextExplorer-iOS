import ComposableArchitecture
import DesignSystem
import Localization
import SwiftUI

/// Toasts split by surface: while a preview cover is up, its toasts render over the cover,
/// otherwise over the list. One `toast` and `fileActionProgressMessage` still drive
/// both: only the visible one is bound.
struct BrowseToasts: ViewModifier {
    let store: StoreOf<BrowseFeature>
    let isInPreview: Bool
    let extraBottomInset: CGFloat

    private var isFrontmost: Bool {
        (store.previewItem != nil) == isInPreview
    }

    func body(content: Content) -> some View {
        content
            .dsToast(messageBinding, extraBottomInset: extraBottomInset)
            .dsToast(progressBinding, extraBottomInset: extraBottomInset)
            .modifier(BrowseOperationProgress(store: store, bottomInset: extraBottomInset, isEnabled: isFrontmost))
    }

    private var messageBinding: Binding<DSToastMessage?> {
        Binding(
            get: { isFrontmost ? toastMessage : nil },
            set: {
                if $0 == nil {
                    store.send(.toastDismissed)
                }
            }
        )
    }

    /// Read only from the store's perspective: `fileActionProgressMessage` clears itself once
    /// the extract or compress effect resolves, so there is nothing for the view to write back:
    /// the toast has no auto dismiss timer to fire early either (`DSToastMessage.progress`
    /// sets `isPersistent`), so the setter is genuinely never called in practice.
    private var progressBinding: Binding<DSToastMessage?> {
        Binding(
            get: { isFrontmost ? store.fileActionProgressMessage.map(DSToastMessage.progress) : nil },
            set: { _ in }
        )
    }

    private var toastMessage: DSToastMessage? {
        let id = store.toast.id
        return switch store.toast.kind {
        case nil: nil
        case let .warning(text): DSToastMessage(icon: IconKit.errorFill, text: text, id: id)
        case let .success(text): .success(text, id: id)
        case let .failure(text): .failure(text, id: id)
        case let .downloaded(text, isInPreview):
            .success(text, actionTitle: L10n.Browse.open, id: id) {
                // From a preview, close the cover first, then switch tabs after a settle.
                store.send(isInPreview ? .previewDownloadsToastButtonTapped : .delegate(.openDownloadsButtonTapped))
            }
        case let .transferred(text, canUndo):
            if canUndo {
                .success(text, actionTitle: L10n.Menu.undo, id: id, action: undo)
            } else {
                .success(text, id: id)
            }
        case let .movedToTrash(count, canUndo):
            if canUndo {
                .success(L10n.Trash.movedToTrash(count), actionTitle: L10n.Menu.undo, id: id, action: undo)
            } else {
                .success(L10n.Trash.movedToTrash(count), actionTitle: L10n.Trash.openTrash, id: id) {
                    store.send(.delegate(.openTrashButtonTapped))
                }
            }
        case let .transferFailed(text):
            .failure(text, actionTitle: L10n.Common.retry, id: id) {
                store.send(.retryTransferButtonTapped, animation: DSMotion.listDiff)
            }
        }
    }

    private func undo() {
        store.send(.undoButtonTapped, animation: DSMotion.listDiff)
    }
}
