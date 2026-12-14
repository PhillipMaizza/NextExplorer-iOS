import CoreModels
import DesignSystem
import FilesSupport
@testable import FilesTransfers
import SwiftUI
import Testing
import TestUtils

@MainActor
struct TransferRowDisplayTests {
    @Test(arguments: [
        (TransferQueueRow.Status.waiting, TransferRowAction?.some(.cancel), IconKit.closeCircle, Color.secondaryDS),
        (.running(progress: nil, detail: nil), .cancel, IconKit.closeCircle, Color.secondaryDS),
        (.done(SampleName.notesText), nil, IconKit.checkmarkCircleFill, Color.positive),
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

    @Test(arguments: [
        (TransferQueueRow.Status.waiting, [TransferRowAction.cancel]),
        (.running(progress: nil, detail: nil), [.cancel]),
        (.done(TestFile.aText), [.clear]),
        (.failed(TestFailure.offline), [.retry, .clear]),
    ])
    func statusOffersItsActions(status: TransferQueueRow.Status, actions: [TransferRowAction]) {
        #expect(status.macActions == actions)
    }
}
