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

    var touchTitle: String {
        switch self {
        case .favorites: L10n.EmptyGuide.favoritesTitleTouch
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
        case .serverProblem: IconKit.error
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

extension ListGuide {
    public var touchInstruction: String {
        touchBody?.split(separator: "\n").first.map(String.init) ?? ""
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

#if os(iOS)
    struct ListGuideCard {
        let icons: EmptyCardIcons
        let title: String
        let message: String
    }

    extension ListGuide {
        var card: ListGuideCard? {
            switch self {
            case .favorites:
                ListGuideCard(
                    icons: EmptyCardIcons(
                        leading: [IconKit.music, IconKit.document],
                        highlighted: IconKit.star,
                        trailing: [IconKit.photo, IconKit.film]
                    ),
                    title: L10n.EmptyGuide.favoritesTitleCard,
                    message: L10n.EmptyGuide.favoritesBodyCard(L10n.Browse.actionAddToFavorites)
                )
            case .sharedByMe:
                ListGuideCard(
                    icons: Self.sharedCardIcons,
                    title: L10n.EmptyGuide.sharedTitleCard,
                    message: L10n.EmptyGuide.sharedBodyCard
                )
            case .sharedWithMe:
                ListGuideCard(icons: Self.sharedCardIcons, title: title, message: message ?? "")
            case .offline:
                ListGuideCard(
                    icons: EmptyCardIcons(
                        leading: [IconKit.film, IconKit.document],
                        highlighted: IconKit.availableOffline,
                        trailing: [IconKit.photo, IconKit.music]
                    ),
                    title: touchTitle,
                    message: touchInstruction
                )
            case .trash:
                ListGuideCard(
                    icons: EmptyCardIcons(
                        leading: [IconKit.document, IconKit.time],
                        highlighted: IconKit.delete,
                        trailing: [IconKit.restore, IconKit.photo]
                    ),
                    title: title,
                    message: bullets.first?.text ?? ""
                )
            case .browseRootUnassigned, .browseRootNoVolumes, .readOnlyFolder, .folderMissing, .serverProblem:
                nil
            }
        }

        private static var sharedCardIcons: EmptyCardIcons {
            EmptyCardIcons(
                leading: [IconKit.photo, IconKit.person],
                highlighted: IconKit.link,
                trailing: [IconKit.people, IconKit.document]
            )
        }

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
    }
#endif
