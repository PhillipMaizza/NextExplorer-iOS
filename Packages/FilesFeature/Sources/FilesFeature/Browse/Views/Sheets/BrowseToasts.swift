import ComposableArchitecture
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// Toasts split by surface: while a preview cover is up, its toasts render over the cover,
/// otherwise over the list. One `toast` and `fileActionProgressMessage` still drive
/// both: only the visible one is bound.
struct BrowseToasts: ViewModifier {
    let store: StoreOf<BrowseFeature>
    let isInPreview: Bool
    let extraBottomInset: CGFloat
    @Environment(\.isRegularLayout) private var isRegularLayout

    private var placement: DSToastPlacement {
        isInPreview ? .screen : .host
    }

    private var isFrontmost: Bool {
        (store.previewItem != nil) == isInPreview
    }

    func body(content: Content) -> some View {
        content
            .dsToast(messageBinding, extraBottomInset: extraBottomInset, placement: placement)
            .dsToast(progressBinding, extraBottomInset: extraBottomInset, placement: placement)
            .modifier(BrowseOperationProgress(
                store: store,
                bottomInset: extraBottomInset,
                isEnabled: isFrontmost,
                placement: placement
            ))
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

    /// The extract or compress card: the X only hides it, the work keeps running until its effect resolves.
    private var progressBinding: Binding<DSToastMessage?> {
        .presented(
            isFrontmost ? store.shownFileActionProgressMessage.map(DSToastMessage.progress) : nil,
            onDismiss: { store.send(.archive(.progressCardCloseButtonTapped)) }
        )
    }

    private var toastMessage: DSToastMessage? {
        let id = store.toast.id
        return switch store.toast.kind {
        case nil: nil
        case let .warning(text): .briefFailure(message: text, id: id)
        case let .success(text): .success(text, id: id)
        case let .clipboardStaged(text, isStagedInPreview):
            isRegularLayout || isStagedInPreview ? .success(text, id: id) : nil
        case let .failure(text): .failure(message: text, id: id)
        case let .downloaded(text, isInPreview):
            .downloading(text, actionTitle: L10n.Browse.showDownloads, id: id) {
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
                .success(L10n.Trash.movedToTrash(count), actionTitle: L10n.Browse.openTrash, id: id) {
                    store.send(.delegate(.openTrashButtonTapped))
                }
            }
        case let .transferFailed(text):
            .failure(message: text, actionTitle: L10n.Common.retry, id: id) {
                store.send(.retryTransferButtonTapped, animation: DSMotion.listDiff)
            }
        }
    }

    private func undo() {
        store.send(.undoButtonTapped, animation: DSMotion.listDiff)
    }
}
