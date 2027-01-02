import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

enum SelectionAction: CaseIterable, Identifiable {
    case getInfo
    case rename
    case shareLink
    case shareKept
    case move
    case copy
    case save
    case offline
    case favorite
    case delete

    var role: ButtonRole? {
        switch self {
        case .delete: .destructive
        case .getInfo, .rename, .shareLink, .shareKept, .move, .copy, .save, .offline, .favorite: nil
        }
    }

    var id: Self {
        self
    }
}

extension SelectionActionsMenu.Availability {
    var actions: [SelectionAction] {
        SelectionAction.allCases.filter(offers)
    }

    func offers(_ action: SelectionAction) -> Bool {
        switch action {
        case .getInfo: single != nil && canGetInfo
        case .rename: single != nil && canWrite
        case .shareLink: single != nil && canShare && !canShareKept
        case .shareKept: canShareKept
        case .move: canTransfer && canMove
        case .copy: canTransfer
        case .save: canSave
        case .offline: canKeepOffline
        case .favorite: canFavorite
        case .delete: canDelete
        }
    }

    func isEnabled(_ action: SelectionAction) -> Bool {
        switch action {
        case .offline: offlineAction != nil
        case .favorite: canChangeFavorite
        case .getInfo, .rename, .shareLink, .shareKept, .move, .copy, .save, .delete: true
        }
    }

    func isRemoval(_ action: SelectionAction) -> Bool {
        switch action {
        case .offline: offlineAction == .remove
        case .delete: true
        case .getInfo, .rename, .shareLink, .shareKept, .move, .copy, .save, .favorite: false
        }
    }

    func title(_ action: SelectionAction) -> String {
        switch action {
        case .getInfo: L10n.Browse.actionGetInfo
        case .rename: L10n.Browse.actionRename
        case .shareLink: L10n.Browse.actionShare
        case .shareKept: L10n.PreviewToolbar.share
        case .move: L10n.Browse.actionMove
        case .copy: L10n.Browse.actionCopy
        case .save: SaveActionStyle.title
        case .offline: offlineAction?.title ?? L10n.Browse.actionKeepOffline
        case .favorite: FavoriteToggle(isFavorite: isAllFavorite).title
        case .delete: L10n.Browse.actionDelete
        }
    }

    func icon(_ action: SelectionAction) -> Image {
        switch action {
        case .getInfo: MenuIcon.getInfo.image
        case .rename: MenuIcon.rename.image
        case .shareLink: MenuIcon.shareLink.image
        case .shareKept: MenuIcon.systemShare.image
        case .move: MenuIcon.move.image
        case .copy: MenuIcon.copy.image
        case .save: MenuIcon.download.image
        case .offline: offlineAction?.icon ?? MenuIcon.keepOffline.image
        case .favorite: FavoriteToggle(isFavorite: isAllFavorite).menuIcon
        case .delete: MenuIcon.delete.image
        }
    }
}

#if os(iOS)
    extension SelectionActionsMenu.Availability {
        func panelActions(onAction: @escaping (SelectionAction) -> Void) -> [DSPanelAction] {
            actions.map { action in
                DSPanelAction(
                    shortTitle(action),
                    accessibilityTitle: title(action),
                    icon: icon(action),
                    role: action.role,
                    isEnabled: isEnabled(action),
                    trigger: .run { onAction(action) }
                )
            }
        }

        private func shortTitle(_ action: SelectionAction) -> String {
            switch action {
            case .shareLink: L10n.CreateShare.sectionShareLink
            case .save: L10n.Common.download
            case .favorite where !isAllFavorite: L10n.FileInfo.quickFavorite
            case .getInfo, .rename, .shareKept, .move, .copy, .offline, .favorite, .delete: title(action)
            }
        }
    }
#endif
