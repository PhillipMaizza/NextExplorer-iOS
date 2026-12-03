import DesignSystem
@testable import FilesFeature
import Localization
import Testing
import TestUtils

struct TrashDisplayTests {
    @Test(arguments: [
        (
            TrashFeature.Confirmation.empty,
            L10n.Trash.confirmEmptyTitle,
            L10n.Trash.confirmEmptyMessage,
            L10n.Trash.emptyTrash
        ),
        (
            .purge(ids: [TestFile.aText, TestFile.bText], forget: false),
            L10n.Trash.confirmDeleteTitle,
            L10n.Trash.confirmDeleteMessage(2),
            L10n.Trash.deletePermanently
        ),
    ])
    func confirmationCopy(confirmation: TrashFeature.Confirmation, title: String, message: String, confirm: String) {
        #expect(confirmation.title == title)
        #expect(confirmation.message == message)
        #expect(confirmation.confirmTitle == confirm)
    }

    @Test(arguments: [
        (TrashRestoreFeature.Phase.idle, false),
        (.inPlace, true),
        (.toFolder(progress: 0.5), false),
    ])
    func onlyInPlaceRestoreShowsAProgressToast(phase: TrashRestoreFeature.Phase, showsToast: Bool) {
        #expect(phase.progressToast == (showsToast ? .progress(L10n.Trash.restoring) : nil))
    }
}
