import CoreModels
import DesignSystem
import Localization
import SwiftUI

extension DSAlertSheet {
    /// Asks what to do when a copy or move lands on names already in the destination: replace them,
    /// keep both (the server renames the incoming ones), or cancel. Raised over the list or over the
    /// gallery, whichever started the transfer.
    static func transferConflict(
        _ conflict: BrowseFeature.TransferConflict?,
        onResolve: @escaping (BrowseFeature.TransferConflictChoice?) -> Void
    ) -> DSAlertSheet {
        DSAlertSheet(
            icon: .warning,
            title: conflict?.title ?? L10n.Browse.transferConflictTitle,
            message: conflict?.message,
            confirmTitle: L10n.Browse.transferConflictKeepBoth,
            dismissTitle: L10n.Dialog.leaveAsIs,
            neutralTitle: L10n.Browse.transferConflictReplace,
            role: .reversible,
            onConfirm: { onResolve(.keepBoth) },
            onNeutral: { onResolve(.replace) },
            onDismiss: { onResolve(nil) }
        )
    }
}

extension BrowseFeature.TransferConflict {
    var title: String {
        count == 1 ? L10n.Browse.transferConflictTitleOne(firstName) : L10n.Browse.transferConflictTitle
    }

    var message: String {
        count == 1 ? L10n.Browse.transferConflictMessageNamed : L10n.Browse.transferConflictMessageMany(count)
    }
}

private enum PreviewSample {
    static func conflict(_ names: [String]) -> BrowseFeature.TransferConflict {
        let items = names.map { FileItem(name: $0, path: "Docs", dateModified: .distantPast, size: 1_024, kind: "pdf") }
        return BrowseFeature.TransferConflict(
            retry: BrowseFeature.TransferRetry(
                items: items,
                destination: "Docs",
                operation: .move,
                shouldClearClipboard: false
            ),
            collidingItems: items
        )
    }
}

#Preview("One name clashes") {
    DSAlertSheet.transferConflict(PreviewSample.conflict([SampleName.reportPDF])) { _ in }
}

#Preview("Several names clash") {
    DSAlertSheet.transferConflict(PreviewSample.conflict([SampleName.reportPDF, "notes.pdf", "plan.pdf"])) { _ in }
}
