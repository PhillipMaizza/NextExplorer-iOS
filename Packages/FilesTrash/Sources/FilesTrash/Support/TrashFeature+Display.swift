import DesignSystem
import Localization

extension TrashFeature.Confirmation {
    var title: String {
        switch self {
        case .empty: L10n.Trash.confirmEmptyTitle
        case .purge: L10n.Trash.confirmDeleteTitle
        case .forget: L10n.Trash.confirmForgetTitle
        }
    }

    var message: String {
        switch self {
        case .empty: L10n.Trash.confirmEmptyMessage
        case let .purge(items):
            if items.count == 1, let item = items.first {
                L10n.Trash.confirmDeleteNamed(item.name)
            } else {
                L10n.Trash.confirmDeleteMessage(items.count)
            }
        case let .forget(item): L10n.Trash.confirmForgetMessage(item.name)
        }
    }

    var confirmTitle: String {
        switch self {
        case .empty: L10n.Trash.emptyTrash
        case .purge: L10n.Trash.deletePermanently
        case .forget: L10n.Trash.forget
        }
    }
}

extension TrashRestoreFeature.Phase {
    func progressToast(onCancel: @escaping () -> Void) -> DSToastMessage? {
        switch self {
        case .inPlace:
            .progress(L10n.Trash.restoring)
        case let .toFolder(progress):
            .transfer(
                L10n.Trash.restoring,
                id: "trash-restore",
                icon: IconKit.restoreTo,
                transfer: .init(
                    .init(fraction: progress, fileName: nil, timeLeft: nil),
                    cancelTitle: L10n.Common.cancel,
                    cancel: onCancel
                )
            )
        default:
            nil
        }
    }
}
