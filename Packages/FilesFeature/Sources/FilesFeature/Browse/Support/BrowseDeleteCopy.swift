import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import SwiftUI

/// The single, bulk and preview delete confirmations, and the prompt about items the trash refused.
/// One builder, so every surface says the same thing about where the items go.
@MainActor
enum BrowseDeleteCopy {
    static func title(confirming item: FileItem?, check: BrowseFeature.DeleteImpactCheck) -> String {
        guard let item else { return L10n.Browse.deleteConfirmTitle }
        if let mixedTitle = mixedTitle(check) { return mixedTitle }
        return isTrashBound(check) ? L10n.Trash.moveOneTitle(item.name) : L10n.Browse.deleteConfirmOne(item.name)
    }

    static func bulkTitle(selected: [FileItem], check: BrowseFeature.DeleteImpactCheck) -> String {
        if selected.count == 1, let item = selected.first {
            return title(confirming: item, check: check)
        }
        if let mixedTitle = mixedTitle(check) { return mixedTitle }
        return isTrashBound(check)
            ? L10n.Trash.moveManyTitle(selected.count)
            : L10n.Browse.deleteConfirmMany(selected.count)
    }

    private static func mixedTitle(_ check: BrowseFeature.DeleteImpactCheck) -> String? {
        mixedPlan(check).map { L10n.Trash.moveMixedTitle($0.trashCount, $0.permanentCount) }
    }

    private static func mixedPlan(_ check: BrowseFeature.DeleteImpactCheck) -> DeleteImpact.TrashPlan? {
        guard let plan = impact(check)?.trash, plan.trashCount > 0, plan.permanentCount > 0 else { return nil }
        return plan
    }

    private static func isTrashBound(_ check: BrowseFeature.DeleteImpactCheck) -> Bool {
        impact(check)?.hasTrashBoundItems ?? false
    }

    /// Whether the confirmation can show. The Mac's native alert keeps the buttons it opened with,
    /// so there it waits for the check that decides between Move to Trash and Delete; the iOS sheet
    /// follows the check as it lands.
    static func isReady(_ check: BrowseFeature.DeleteImpactCheck) -> Bool {
        #if os(macOS)
            check != .checking
        #else
            true
        #endif
    }

    static func isReversible(_ check: BrowseFeature.DeleteImpactCheck) -> Bool {
        guard let impact = impact(check), impact.hasTrashBoundItems else { return false }
        return impact.trash?.permanentCount == 0
    }

    static func role(_ check: BrowseFeature.DeleteImpactCheck) -> DSAlertSheet.Role {
        if isReversible(check) { return .reversible }
        return impact(check)?.hasTrashBoundItems == true ? .destructiveEitherWay : .destructive
    }

    private static func confirmTitle(_ check: BrowseFeature.DeleteImpactCheck) -> String {
        if mixedPlan(check) != nil { return L10n.Trash.moveAndDelete }
        return isTrashBound(check) ? L10n.Trash.moveToTrash : L10n.Common.delete
    }

    /// The confirmation. Where the trash will take anything, the main button moves to the trash and
    /// a second one deletes for good; otherwise one button deletes, as before the trash.
    static func alert(
        title: String,
        check: BrowseFeature.DeleteImpactCheck,
        onConfirm: @escaping () -> Void,
        onDeletePermanently: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) -> DSAlertSheet {
        let isTrashBound = isTrashBound(check)
        return DSAlertSheet(
            icon: .delete,
            title: title,
            message: message(check),
            confirmTitle: confirmTitle(check),
            dismissTitle: L10n.Dialog.keepFiles,
            neutralTitle: isTrashBound ? L10n.Trash.deletePermanently : nil,
            role: role(check),
            confirmState: check.confirmState,
            onConfirm: onConfirm,
            onNeutral: isTrashBound ? onDeletePermanently : nil,
            onDismiss: onDismiss
        )
    }

    /// Where the items go, why some cannot go to the trash, and what happens to their share links.
    static func message(_ check: BrowseFeature.DeleteImpactCheck) -> String {
        switch check {
        case .checking: L10n.Browse.deleteChecking
        case .unavailable: L10n.Browse.deleteUnchecked
        case .idle, .loaded: checkedMessage(check)
        }
    }

    private static func checkedMessage(_ check: BrowseFeature.DeleteImpactCheck) -> String {
        var lines: [String] = []
        let impact = impact(check)
        if let plan = impact?.trash, plan.trashCount > 0 {
            lines.append(plan.retentionDays.map { L10n.Trash.deleteMessage($0) } ?? L10n.Trash.deleteMessageGeneric)
            if plan.permanentCount > 0 {
                lines += plan.permanentReasons.map(\.message)
            }
        } else {
            lines.append(L10n.Browse.deleteMessage)
            let reasons = impact?.trash?.permanentReasons.filter { $0 != .disabled } ?? []
            lines += reasons.map(\.message)
        }
        if let shareLine = shareLine(check) {
            lines.append(shareLine)
        }
        return lines.joined(separator: "\n\n")
    }

    /// The prompt after a delete that the trash refused for some items, which are still on disk.
    static func keptAlert(
        _ kept: [BrowseFeature.KeptDelete],
        onDeletePermanently: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) -> DSAlertSheet {
        DSAlertSheet(
            icon: .failure,
            title: L10n.Trash.keptTitle,
            message: (kept.map(keptLine) + [L10n.Trash.keptPermanentWarning]).joined(separator: "\n\n"),
            confirmTitle: L10n.Trash.deletePermanently,
            dismissTitle: L10n.Dialog.keepFiles,
            role: .destructive,
            onConfirm: onDeletePermanently,
            onDismiss: onDismiss
        )
    }

    private static func impact(_ check: BrowseFeature.DeleteImpactCheck) -> DeleteImpact? {
        guard case let .loaded(impact) = check else { return nil }
        return impact
    }

    private static func shareLine(_ check: BrowseFeature.DeleteImpactCheck) -> String? {
        switch check {
        case let .loaded(impact) where impact.shareCount > 0 && impact.hasTrashBoundItems:
            L10n.Trash.deleteLinkedShares(impact.shareCount)
        case let .loaded(impact) where impact.shareCount == 1:
            L10n.Browse.deleteLinkedSharesOne
        case let .loaded(impact) where impact.shareCount > 1:
            L10n.Browse.deleteLinkedSharesMany(impact.shareCount)
        case .idle, .checking, .unavailable, .loaded:
            nil
        }
    }

    private static func keptLine(_ kept: BrowseFeature.KeptDelete) -> String {
        if kept.reason == .tooLarge, let size = kept.size, let budget = kept.budgetBytes {
            return L10n.Trash.keptTooLarge(kept.item.name, FileSizeFormat.string(size), FileSizeFormat.string(budget))
        }
        return L10n.Trash.keptReason(kept.item.name, (kept.reason ?? .unknown).message)
    }
}

extension TrashRefusal {
    /// Why an item cannot go to the trash, as one sentence.
    var message: String {
        switch self {
        case .disabled: L10n.Trash.reasonDisabled
        case .otherDevice: L10n.Trash.reasonOtherDevice
        case .tooLarge: L10n.Trash.reasonTooLarge
        case .zoneRoot: L10n.Trash.reasonZoneRoot
        case .zoneUnwritable: L10n.Trash.reasonZoneUnwritable
        case .noZone: L10n.Trash.reasonNoZone
        case .unknown: L10n.Trash.reasonUnknown
        }
    }
}

private extension BrowseFeature.DeleteImpactCheck {
    var confirmState: DSConfirmState {
        switch self {
        case .checking: .preparing
        case .idle, .loaded, .unavailable: .ready
        }
    }
}
