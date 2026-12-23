import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
@testable import FilesTransfers
import Localization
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

    private static func row(_ status: TransferQueueRow.Status) -> TransferQueueRow {
        TransferQueueRow(id: UUID(0), name: SampleName.notesText, status: status)
    }

    @Test(arguments: [
        ([TransferQueueRow.Status.failed(TestFailure.offline)], [TransferQueueNote]()),
        ([.blocked(TestFailure.offline, .signIn), .blocked(TestFailure.offline, .retry)], []),
        (
            [.blocked(TestFailure.offline, .openSettings), .blocked(TestFailure.offline, .openSettings)],
            [TransferQueueNote(message: TestFailure.offline, remedy: .openSettings)]
        ),
        (
            [.blocked(TestFailure.offline, .fixCertificate), .blocked(TestFailure.offline, .openSettings)],
            [
                TransferQueueNote(message: TestFailure.offline, remedy: .fixCertificate),
                TransferQueueNote(message: TestFailure.offline, remedy: .openSettings),
            ]
        ),
    ])
    func eachReasonIsExplainedOnceAboveTheQueue(statuses: [TransferQueueRow.Status], notes: [TransferQueueNote]) {
        #expect(statuses.map(Self.row).notes == notes)
    }

    @Test(arguments: [
        (TransferRemedy.signIn, TransferQueue.uploads, TestFailure.offline),
        (.openSettings, .uploads, L10n.Uploads.failedGeneric),
        (.fixCertificate, .downloads, L10n.DownloadQueue.failedGeneric),
    ])
    func aRowWithAReasonAboveTheQueueReadsAsFailed(remedy: TransferRemedy, queue: TransferQueue, caption: String) {
        #expect(Self.row(.blocked(TestFailure.offline, remedy)).shownCaption(in: queue) == caption)
    }
}
