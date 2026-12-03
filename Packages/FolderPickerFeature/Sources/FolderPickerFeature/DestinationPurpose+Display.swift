import Localization

extension DestinationPickerFeature.Purpose {
    var title: String {
        switch self {
        case .upload: L10n.Uploads.destinationTitle
        case .move: L10n.Browse.destinationPickerMoveTitle
        case .copy: L10n.Browse.destinationPickerCopyTitle
        case .restore: L10n.Trash.restoreToTitle
        case .replaceFile: L10n.Browse.destinationPickerReplaceTitle
        case .launchFolder: L10n.Browse.actionOpenAtLaunch
        }
    }

    var confirmTitle: String {
        switch self {
        case .upload: L10n.Uploads.destinationConfirm
        case .move: L10n.Browse.destinationPickerConfirmMove
        case .copy: L10n.Browse.destinationPickerConfirmCopy
        case .restore: L10n.Trash.restoreHere
        case .replaceFile: L10n.Browse.transferConflictReplace
        case .launchFolder: L10n.Common.select
        }
    }
}
