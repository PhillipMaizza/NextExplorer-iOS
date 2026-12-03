import DesignSystem
@testable import FilesFeature
import Localization
import SwiftUI
import Testing

@MainActor
struct ListGuideDisplayTests {
    @Test(arguments: [
        (ListGuide.favorites, L10n.EmptyGuide.favoritesTitle, IconKit.star, IconKit.star, String?.none),
        (.sharedByMe, L10n.EmptyGuide.sharedTitle, IconKit.link, IconKit.link, nil),
        (
            .sharedWithMe,
            L10n.EmptyGuide.sharedWithMeTitle,
            IconKit.link,
            IconKit.macSidebarShared,
            L10n.Shared.emptyWithMe
        ),
        (.offline, L10n.EmptyGuide.offlineTitle, IconKit.availableOffline, IconKit.availableOffline, nil),
        (.trash(retentionDays: 30), L10n.EmptyGuide.trashTitle, IconKit.delete, IconKit.delete, nil),
        (
            .browseRootUnassigned,
            L10n.EmptyGuide.browseRootUnassignedTitle,
            IconKit.server,
            IconKit.macSidebarBrowse,
            L10n.EmptyGuide.browseRootUnassignedBody
        ),
        (.browseRootNoVolumes, L10n.EmptyGuide.browseRootNoVolumesTitle, IconKit.server, IconKit.macSidebarBrowse, nil),
        (.readOnlyFolder(canDownload: true), L10n.EmptyGuide.readOnlyTitle, IconKit.lock, IconKit.lock, nil),
        (
            .folderMissing,
            L10n.EmptyGuide.folderMissingTitle,
            IconKit.folder,
            IconKit.folder,
            L10n.EmptyGuide.folderMissingBody
        ),
        (
            .serverProblem(statusCode: 500),
            L10n.EmptyGuide.serverProblemTitle,
            IconKit.warning,
            IconKit.warning,
            L10n.EmptyGuide.serverProblemBody
        ),
    ])
    func guideLooks(guide: ListGuide, title: String, icon: Image, macIcon: Image, message: String?) {
        #expect(guide.title == title)
        #expect(guide.icon == icon)
        #expect(guide.macIcon == macIcon)
        #expect(guide.message == message)
    }

    @Test(arguments: [
        (ListGuide.favorites, true, L10n.EmptyGuide.favoritesTitleTouch),
        (.favorites, false, L10n.EmptyGuide.favoritesTitle),
        (.offline, true, L10n.EmptyGuide.offlineTitleDevice),
        (.offline, false, L10n.EmptyGuide.offlineTitleDevice),
        (.sharedByMe, true, L10n.EmptyGuide.sharedTitle),
        (.sharedWithMe, false, L10n.EmptyGuide.sharedWithMeTitle),
        (.trash(retentionDays: nil), true, L10n.EmptyGuide.trashTitle),
        (.browseRootUnassigned, true, L10n.EmptyGuide.browseRootUnassignedTitle),
        (.browseRootNoVolumes, false, L10n.EmptyGuide.browseRootNoVolumesTitle),
        (.readOnlyFolder(canDownload: false), true, L10n.EmptyGuide.readOnlyTitle),
        (.folderMissing, false, L10n.EmptyGuide.folderMissingTitle),
        (.serverProblem(statusCode: 500), true, L10n.EmptyGuide.serverProblemTitle),
    ])
    func touchTitle(guide: ListGuide, isRegularLayout: Bool, title: String) {
        #expect(guide.touchTitle(isRegularLayout: isRegularLayout) == title)
    }

    @Test(arguments: [
        (ListGuide.favorites, [String]()),
        (.sharedByMe, []),
        (.sharedWithMe, []),
        (.offline, []),
        (
            .trash(retentionDays: 30),
            [L10n.Trash.subtitle(30), L10n.EmptyGuide.trashRestore, L10n.EmptyGuide.trashShareLinks]
        ),
        (.trash(retentionDays: nil), [L10n.EmptyGuide.trashRestore, L10n.EmptyGuide.trashShareLinks]),
        (.browseRootUnassigned, []),
        (.browseRootNoVolumes, [L10n.EmptyGuide.browseRootVolumeFolders, L10n.EmptyGuide.browseRootAddFolder]),
        (.readOnlyFolder(canDownload: true), [L10n.EmptyGuide.readOnlyOpen, L10n.EmptyGuide.readOnlyLocked]),
        (.readOnlyFolder(canDownload: false), [L10n.EmptyGuide.readOnlyOpenOnly, L10n.EmptyGuide.readOnlyLocked]),
        (.folderMissing, []),
        (.serverProblem(statusCode: 500), []),
    ])
    func bullets(guide: ListGuide, texts: [String]) {
        #expect(guide.bullets.map(\.text) == texts)
    }
}
