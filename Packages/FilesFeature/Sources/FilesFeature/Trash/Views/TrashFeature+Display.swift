import DesignSystem
import Localization

extension TrashFeature.Confirmation {
    var title: String {
        switch self {
        case .empty: L10n.Trash.confirmEmptyTitle
        case .purge: L10n.Trash.confirmDeleteTitle
        }
    }

    var message: String {
        switch self {
        case .empty: L10n.Trash.confirmEmptyMessage
        case let .purge(ids, _): L10n.Trash.confirmDeleteMessage(ids.count)
        }
    }

    var confirmTitle: String {
        switch self {
        case .empty: L10n.Trash.emptyTrash
        case .purge: L10n.Trash.deletePermanently
        }
    }
}

extension TrashRestoreFeature.Phase {
    var progressToast: DSToastMessage? {
        self == .inPlace ? .progress(L10n.Trash.restoring) : nil
    }
}
