@testable import FolderPickerFeature
import Localization
import Testing

struct DestinationPurposeDisplayTests {
    @Test(arguments: [
        (DestinationPickerFeature.Purpose.upload, L10n.Uploads.destinationTitle, L10n.Uploads.destinationConfirm),
        (.move, L10n.Browse.destinationPickerMoveTitle, L10n.Browse.destinationPickerConfirmMove),
        (.copy, L10n.Browse.destinationPickerCopyTitle, L10n.Browse.destinationPickerConfirmCopy),
        (.restore, L10n.Trash.restoreToTitle, L10n.Trash.restoreHere),
        (.replaceFile, L10n.Browse.destinationPickerReplaceTitle, L10n.Browse.transferConflictReplace),
        (.launchFolder, L10n.Browse.actionOpenAtLaunch, L10n.Common.select),
    ])
    func purposeNamesTheSheetAndItsButton(
        purpose: DestinationPickerFeature.Purpose,
        title: String,
        confirmTitle: String
    ) {
        #expect(purpose.title == title)
        #expect(purpose.confirmTitle == confirmTitle)
    }
}
