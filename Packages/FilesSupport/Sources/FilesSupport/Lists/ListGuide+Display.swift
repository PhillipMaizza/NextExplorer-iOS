import DesignSystem
import Localization
import SwiftUI

struct ListGuideBullet {
    let icon: Image?
    let macIcon: Image
    let text: String
}

extension ListGuide {
    var title: String {
        switch self {
        case .favorites: L10n.EmptyGuide.favoritesTitle
        case .sharedByMe: L10n.EmptyGuide.sharedTitle
        case .sharedWithMe: L10n.EmptyGuide.sharedWithMeTitle
        case .offline: L10n.EmptyGuide.offlineTitle
        case .trash: L10n.EmptyGuide.trashTitle
        case .browseRootUnassigned: L10n.EmptyGuide.browseRootUnassignedTitle
        case .browseRootNoVolumes: L10n.EmptyGuide.browseRootNoVolumesTitle
        case .readOnlyFolder: L10n.EmptyGuide.readOnlyTitle
        case .folderMissing: L10n.EmptyGuide.folderMissingTitle
        case .serverProblem: L10n.EmptyGuide.serverProblemTitle
        }
    }

    func touchTitle(isRegularLayout: Bool) -> String {
        switch self {
        case .favorites: isRegularLayout ? L10n.EmptyGuide.favoritesTitleTouch : title
        case .offline: L10n.EmptyGuide.offlineTitleDevice
        default: title
        }
    }

    var icon: Image {
        switch self {
        case .favorites: IconKit.star
        case .sharedByMe, .sharedWithMe: IconKit.link
        case .offline: IconKit.availableOffline
        case .trash: IconKit.delete
        case .browseRootUnassigned, .browseRootNoVolumes: IconKit.serverRack
        case .readOnlyFolder: IconKit.lock
        case .folderMissing: IconKit.folder
        case .serverProblem: IconKit.warning
        }
    }

    var macIcon: Image {
        switch self {
        case .sharedWithMe: IconKit.link
        case .browseRootUnassigned, .browseRootNoVolumes: IconKit.folder
        default: icon
        }
    }

    var message: String? {
        switch self {
        case .sharedWithMe: L10n.Shared.emptyWithMe
        case .browseRootUnassigned: L10n.EmptyGuide.browseRootUnassignedBody
        case .folderMissing: L10n.EmptyGuide.folderMissingBody
        case .serverProblem: L10n.EmptyGuide.serverProblemBody
        default: nil
        }
    }

    var bullets: [ListGuideBullet] {
        switch self {
        case let .trash(retentionDays):
            (retentionDays.map {
                [ListGuideBullet(icon: IconKit.time, macIcon: IconKit.time, text: L10n.Trash.subtitle($0))]
            } ?? []) + [
                ListGuideBullet(icon: IconKit.restore, macIcon: IconKit.restore, text: L10n.EmptyGuide.trashRestore),
                ListGuideBullet(
                    icon: IconKit.link,
                    macIcon: IconKit.link,
                    text: L10n.EmptyGuide.trashShareLinks
                ),
            ]
        case .browseRootNoVolumes:
            [
                ListGuideBullet(
                    icon: nil,
                    macIcon: IconKit.folder,
                    text: L10n.EmptyGuide.browseRootVolumeFolders
                ),
                ListGuideBullet(
                    icon: nil,
                    macIcon: IconKit.retry,
                    text: L10n.EmptyGuide.browseRootAddFolder
                ),
            ]
        case let .readOnlyFolder(canDownload):
            [
                ListGuideBullet(
                    icon: IconKit.eye,
                    macIcon: IconKit.eye,
                    text: canDownload ? L10n.EmptyGuide.readOnlyOpen : L10n.EmptyGuide.readOnlyOpenOnly
                ),
                ListGuideBullet(icon: IconKit.lock, macIcon: IconKit.lock, text: L10n.EmptyGuide.readOnlyLocked),
            ]
        default: []
        }
    }
}

#if os(iOS)
    extension ListGuide {
        var usesRegularGuide: Bool {
            switch self {
            case .favorites, .sharedByMe, .sharedWithMe, .offline, .trash, .readOnlyFolder, .browseRootNoVolumes,
                 .browseRootUnassigned: true
            case .folderMissing, .serverProblem: false
            }
        }

        var touchAction: TouchMenuAction? {
            switch self {
            case .favorites: .favorite
            case .sharedByMe: .shareLink
            case .offline: .offline
            default: nil
            }
        }

        var touchBody: String? {
            switch self {
            case .favorites: L10n.EmptyGuide.favoritesBodyTouch(
                    L10n.Browse.actionAddToFavorites,
                    L10n.Favorites.actionEdit
                )
            case .sharedByMe: L10n.EmptyGuide.sharedBodyTouch(L10n.Browse.actionShare)
            case .offline: L10n.EmptyGuide.offlineBodyTouch(L10n.Browse.actionAvailableOffline)
            default: nil
            }
        }
    }
#endif
