import DesignSystem
@testable import FilesFeature
import Localization
import SwiftUI
import Testing
import TestUtils

@MainActor
struct TransferRowDisplayTests {
    @Test(arguments: [
        (TransferRowAction.cancel, L10n.Common.cancel, IconKit.close, Color.secondaryDS),
        (.retry, L10n.Common.retry, IconKit.retryCircleFill, Color.accentText),
        (.clear, L10n.Common.clear, IconKit.closeCircle, Color.secondaryDS),
    ])
    func actionLooks(action: TransferRowAction, label: String, icon: Image, tint: Color) {
        #expect(action.label == label)
        #expect(action.macIcon == icon)
        #expect(action.macTint == tint)
    }

    @Test(arguments: [
        (TransferQueueRow.Status.waiting, true, Color.secondaryDS, String?.some(L10n.Uploads.statusWaiting)),
        (.running(progress: 0.5, detail: TestFile.aText), false, Color.primaryDS, nil),
        (.done(TestFile.notes), false, Color.primaryDS, TestFile.notes),
        (.failed(TestFailure.offline), false, Color.primaryDS, TestFailure.offline),
    ])
    func onlyWaitingRowsDimTheirName(
        status: TransferQueueRow.Status,
        isWaiting: Bool,
        nameTint: Color,
        caption: String?
    ) {
        #expect(status.isWaiting == isWaiting)
        #expect(status.nameTint == nameTint)
        #expect(status.captionText == caption)
    }

    @Test(arguments: [
        (TransferQueueRow.Status.waiting, nil, nil, nil),
        (.running(progress: nil, detail: nil), nil, nil, nil),
        (.done(TestFile.notes), IconKit.checkmarkCircleFill, Color.positiveText, L10n.Common.done),
        (.failed(TestFailure.offline), IconKit.errorFill, Color.negativeText, nil),
    ])
    func finishedRowsCarryABadge(status: TransferQueueRow.Status, icon: Image?, tint: Color?, label: String?) {
        #expect(status.badge?.icon == icon)
        #expect(status.badge?.tint == tint)
        #expect(status.badge?.label == label)
    }

    @Test(arguments: [
        (TransferQueueRow.Status.waiting, TransferRowAction?.some(.cancel), IconKit.closeCircle, Color.secondaryDS),
        (.running(progress: nil, detail: nil), .cancel, IconKit.closeCircle, Color.secondaryDS),
        (.done(TestFile.notes), nil, IconKit.checkmarkCircleFill, Color.positive),
        (.failed(TestFailure.offline), .retry, IconKit.retry, Color.accent),
    ])
    func phoneControlFollowsTheStatus(
        status: TransferQueueRow.Status,
        action: TransferRowAction?,
        icon: Image,
        tint: Color
    ) {
        #expect(status.phoneAction == action)
        #expect(status.phoneControlIcon == icon)
        #expect(status.phoneControlTint == tint)
    }
}
