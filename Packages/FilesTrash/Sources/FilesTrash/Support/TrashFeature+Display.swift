import CoreModels
import DesignSystem
import Localization

extension TrashFeature.Confirmation {
    var title: String {
        switch self {
        case .empty: L10n.Trash.confirmEmptyTitle
        case .purge, .forget: L10n.Trash.confirmDeleteTitle
        }
    }

    var message: String {
        switch self {
        case let .empty(items):
            [
                L10n.Trash.confirmEmptyCount(items.count),
                unavailableLine(items),
            ].compactMap(\.self).joined(separator: "\n\n")
        case let .purge(items):
            if items.count == 1, let item = items.first {
                L10n.Trash.confirmDeleteNamed(item.name)
            } else {
                [
                    L10n.Trash.confirmDeleteMessage(items.count),
                    unavailableLine(items),
                ].compactMap(\.self).joined(separator: "\n\n")
            }
        case let .forget(item): L10n.Trash.confirmDeleteUnavailable(item.name)
        }
    }

    private func unavailableLine(_ items: [TrashItem]) -> String? {
        let count = items.count { !$0.isAvailable }
        return count == 0 ? nil : L10n.Trash.confirmDeleteSomeUnavailable(count)
    }

    var confirmTitle: String {
        switch self {
        case .empty: L10n.Trash.emptyTrash
        case .purge, .forget: L10n.Trash.deletePermanently
        }
    }
}

extension TrashRestoreFeature.Phase {
    func progressToast(onCancel: @escaping () -> Void) -> DSToastMessage? {
        switch self {
        case .inPlace: progressToast(fraction: nil, onCancel: onCancel)
        case let .toFolder(progress): progressToast(fraction: progress, onCancel: onCancel)
        case .idle: nil
        }
    }

    private func progressToast(fraction: Double?, onCancel: @escaping () -> Void) -> DSToastMessage {
        .transfer(
            L10n.Trash.restoring,
            id: "trash-restore",
            icon: IconKit.restore,
            transfer: .init(
                .init(fraction: fraction, fileName: nil, timeLeft: nil),
                cancelTitle: L10n.Common.cancel,
                cancel: onCancel
            )
        )
    }
}
