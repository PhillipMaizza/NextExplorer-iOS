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
        case .accessRule, .serverFolder: L10n.Uploads.reviewChooseFolder
        }
    }

    func headerTitle(itemCount: Int, fallback: String) -> String {
        switch self {
        case .move where itemCount > 0: L10n.Browse.destinationPickerMoveItems(itemCount)
        case .copy where itemCount > 0: L10n.Browse.destinationPickerCopyItems(itemCount)
        case .restore where itemCount > 0: L10n.Trash.restoreItems(itemCount)
        case .upload where itemCount == 1: L10n.Uploads.reviewTitleOne
        case .upload where itemCount > 1: L10n.Uploads.reviewTitleMany(itemCount)
        case .move, .copy, .upload, .restore, .replaceFile, .launchFolder, .accessRule, .serverFolder: fallback
        }
    }

    func phoneTitle(itemNames: [String]) -> String {
        switch self {
        case .move where itemNames.count == 1: L10n.Browse.destinationPickerMoveNamed(itemNames[0])
        case .copy where itemNames.count == 1: L10n.Browse.destinationPickerCopyNamed(itemNames[0])
        case .restore: title
        default: headerTitle(itemCount: itemNames.count, fallback: title)
        }
    }

    var confirmTitle: String {
        switch self {
        case .upload: L10n.Uploads.destinationConfirm
        case .move: L10n.Browse.destinationPickerConfirmMove
        case .copy: L10n.Browse.destinationPickerConfirmCopy
        case .restore: L10n.Trash.restoreHere
        case .replaceFile: L10n.Browse.transferConflictReplace
        case .launchFolder: L10n.Browse.openFolderAtLaunch
        case .accessRule, .serverFolder: L10n.MacSettings.choose
        }
    }
}
