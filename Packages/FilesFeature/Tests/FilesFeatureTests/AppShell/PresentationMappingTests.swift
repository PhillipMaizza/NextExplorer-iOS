import CoreModels
import DesignSystem
@testable import FilesFeature
import Foundation
import Localization
import SwiftUI
import Testing
import TestUtils

@MainActor
struct PresentationMappingTests {
    @Test(arguments: [
        (
            OfflineDownloadProgress.Phase.failed(TestFailure.offline),
            TransferQueueRow.Status.failed(TestFailure.offline)
        ),
        (.downloading, .running(progress: 0.5, detail: TestFile.aText)),
        (.preparing, .running(progress: nil, detail: nil)),
        (.idle, .waiting),
        (.completed, .waiting),
        (.waitingForNetwork, .waiting),

    ])
    func offlinePhaseMapsToTransferStatus(
        phase: OfflineDownloadProgress.Phase,
        expected: TransferQueueRow.Status
    ) {
        var progress = OfflineDownloadProgress()
        progress.phase = phase
        progress.filesTotal = 2
        progress.unitsDone = 1
        #expect(progress.transferStatus(timeLeft: TestFile.aText) == expected)
    }

    @Test(arguments: [
        (OfflineDownloadProgress.Phase.downloading, true),
        (.preparing, false),
        (.idle, false),
        (.failed(TestFailure.offline), false),
    ])
    func offlineBarProgressExistsOnlyWhileDownloading(phase: OfflineDownloadProgress.Phase, hasProgress: Bool) {
        var progress = OfflineDownloadProgress()
        progress.phase = phase
        #expect((progress.barProgress != nil) == hasProgress)
    }

    @Test(arguments: [
        (DownloadQueueFeature.DownloadJob.Status.queued, TransferQueueRow.Status.waiting),
        (.downloading, .running(progress: nil, detail: TestFile.bText)),
        (.completed, .done(TestFile.notes)),
        (.failed(TestFailure.serverDown), .failed(TestFailure.serverDown)),
    ])
    func downloadJobMapsToTransferStatus(
        status: DownloadQueueFeature.DownloadJob.Status,
        expected: TransferQueueRow.Status
    ) {
        let item = FileItem(
            name: TestFile.aText,
            path: TestFolder.docs,
            dateModified: MockDate.date,
            size: 1,
            kind: TestKind.text
        )
        let job = DownloadQueueFeature.DownloadJob(id: TestID.uuid(), item: item, status: status)
        #expect(job.transferStatus(detail: TestFile.bText, savedLabel: TestFile.notes) == expected)
    }

    @Test(arguments: [
        (ListPhase.empty, false),
        (.content, true),
        (.loading, true),
        (.error, true),
        (.noResults, true),
    ])
    func listPhaseShowsFootnoteExceptWhenEmpty(phase: ListPhase, expected: Bool) {
        #expect(phase.showsFootnote == expected)
        #expect(phase.showsSearchField == expected)
    }

    @Test(arguments: [BrowseFeature.SortDirection.ascending, .descending])
    func sortDirectionRoundTripsThroughSortOrder(direction: BrowseFeature.SortDirection) {
        #expect(BrowseFeature.SortDirection(direction.sortOrder) == direction)
        #expect(direction.toggled != direction)
    }

    @Test(arguments: [
        (OfflineBulkAction.remove, true),
        (.add, false),
    ])
    func onlyRemoveIsDestructive(action: OfflineBulkAction, isDestructive: Bool) {
        #expect((action.role == .destructive) == isDestructive)
        #expect((action.tint != nil) == isDestructive)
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

    @Test(arguments: [
        (MainTabFeature.Tab.browse, L10n.Tab.browse, AccessibilityIdentifiers.Tab.browse, IconKit.macSidebarBrowse),
        (.favorites, L10n.Tab.favorites, AccessibilityIdentifiers.Tab.favorites, IconKit.macSidebarFavorites),
        (.shared, L10n.Tab.shared, AccessibilityIdentifiers.Tab.shared, IconKit.macSidebarShared),
        (.downloads, L10n.Tab.offline, AccessibilityIdentifiers.Tab.downloads, IconKit.macSidebarOffline),
        (.settings, L10n.Tab.settings, AccessibilityIdentifiers.Tab.settings, IconKit.macSidebarSettings),
        (.trash, L10n.Trash.title, AccessibilityIdentifiers.Tab.trash, IconKit.macSidebarTrash),
    ])
    func tabNamesAndSidebarIcon(tab: MainTabFeature.Tab, title: String, identifier: String, macIcon: Image) {
        #expect(tab.title == title)
        #expect(tab.accessibilityIdentifier == identifier)
        #expect(tab.macSidebarIcon == macIcon)
    }

    @Test(arguments: [
        (
            MainTabFeature.Tab.browse,
            IconKit.tabBrowseFill,
            IconKit.tabBrowse,
            IconKit.tabBrowseFillSmall,
            IconKit.tabBrowseSmall
        ),
        (
            .favorites,
            IconKit.tabFavoritesFill,
            IconKit.tabFavorites,
            IconKit.tabFavoritesFillSmall,
            IconKit.tabFavoritesSmall
        ),
        (.shared, IconKit.tabShareFill, IconKit.tabShare, IconKit.tabShareFillSmall, IconKit.tabShareSmall),
        (
            .downloads,
            IconKit.tabDownloadsFill,
            IconKit.tabDownloads,
            IconKit.tabDownloadsFillSmall,
            IconKit.tabDownloadsSmall
        ),
        (
            .settings,
            IconKit.tabSettingsFill,
            IconKit.tabSettings,
            IconKit.tabSettingsFillSmall,
            IconKit.tabSettingsSmall
        ),
        (.trash, IconKit.delete, IconKit.delete, IconKit.delete, IconKit.delete),
    ])
    func tabIconFillsWhenSelected(
        tab: MainTabFeature.Tab,
        selected: Image,
        plain: Image,
        smallSelected: Image,
        small: Image
    ) {
        #expect(tab.icon(isSelected: true) == selected)
        #expect(tab.icon(isSelected: false) == plain)
        #expect(tab.smallIcon(isSelected: true) == smallSelected)
        #expect(tab.smallIcon(isSelected: false) == small)
    }
}
