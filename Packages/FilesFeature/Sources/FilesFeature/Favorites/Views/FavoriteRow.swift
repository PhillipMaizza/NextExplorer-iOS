import CoreModels
import DesignSystem
import FilesSettings
import FilesSupport
import Localization
import SwiftUI

/// One favorite in the Favorites list, built on the shared `SelectableListRow` shell: tap toggles
/// selection while selecting, otherwise opens the folder; edit + remove hang off the swipes and
/// the shared context menu.
struct FavoriteListRow<Menu: View>: View {
    let favorite: Favorite
    let isFirst: Bool
    let isLast: Bool
    let isSelecting: Bool
    let isSelected: Bool
    let isKept: Bool
    let onToggleSelection: () -> Void
    let onOpen: () -> Void
    let onEdit: () -> Void
    let onRemove: () -> Void
    @ViewBuilder let contextMenu: () -> Menu

    var body: some View {
        SelectableListRow(
            selectionID: favorite.id,
            isSelecting: isSelecting,
            isSelected: isSelected,
            isFirst: isFirst,
            isLast: isLast,
            onTap: isSelecting ? onToggleSelection : onOpen
        ) {
            FileRowView(
                name: favorite.displayName,
                isDirectory: true,
                subtitle: favorite.parentText,
                customIcon: FavoriteIcon.rowSymbol(for: favorite.icon),
                customIconTint: FavoriteColor.resolve(favorite.color),
                isCustomIconFilled: FavoriteIcon.isFilled(favorite.icon),
                isAvailableOffline: isKept
            )
        } leadingSwipe: {
            if !isSelecting {
                Button(action: onEdit) {
                    IconKit.rename
                }
                .tint(.positive)
                .accessibilityLabel(L10n.Favorites.actionEdit)
            }
        } trailingSwipe: {
            if !isSelecting {
                Button(action: onRemove) {
                    IconKit.unfavorite
                }
                .tint(.negative)
                .accessibilityLabel(L10n.Favorites.actionRemoveFromFavorites)
            }
        } contextMenu: {
            if !isSelecting {
                contextMenu()
            }
        }
    }
}

struct FavoriteGridCell<Menu: View>: View {
    let favorite: Favorite
    let isSelecting: Bool
    let isSelected: Bool
    let isKept: Bool
    let onToggleSelection: () -> Void
    let onOpen: () -> Void
    @ViewBuilder let contextMenu: () -> Menu

    @Environment(\.isRegularLayout) private var isRegularLayout

    var body: some View {
        SelectableGridCell(
            selectionID: favorite.id,
            isSelecting: isSelecting,
            isSelected: isSelected,
            onTap: isSelecting ? onToggleSelection : onOpen
        ) {
            GridCellView(
                name: favorite.displayName,
                isDirectory: true,
                customIcon: FavoriteIcon.rowSymbol(for: favorite.icon),
                customIconTint: FavoriteColor.resolve(favorite.color),
                isCustomIconFilled: FavoriteIcon.isFilled(favorite.icon),
                isAvailableOffline: isKept,
                subtitle: isRegularLayout ? favorite.locationText : favorite.parentText
            )
        } contextMenu: {
            if !isSelecting {
                contextMenu()
            }
        }
    }
}

extension Favorite {
    var parentText: String? {
        path.split(separator: "/").count > 1 ? locationText : nil
    }

    var locationText: String {
        let path = String(path.drop { $0 == "/" }) as NSString
        return InspectorLocation.trail(parent: path.deletingLastPathComponent)
    }
}

private extension Favorite {
    static var preview: Favorite {
        Favorite(
            id: "preview-projects",
            path: "/Documents/Projects",
            label: SampleName.projects,
            icon: "folder",
            color: nil,
            position: 0,
            createdAt: Date(),
            updatedAt: Date()
        )
    }
}

#Preview("List row") {
    DSGroupedList {
        FavoriteListRow(
            favorite: .preview,
            isFirst: true,
            isLast: false,
            isSelecting: false,
            isSelected: false,
            isKept: true,
            onToggleSelection: {},
            onOpen: {},
            onEdit: {},
            onRemove: {}
        ) {
            EmptyView()
        }
        FavoriteListRow(
            favorite: .preview,
            isFirst: false,
            isLast: true,
            isSelecting: true,
            isSelected: true,
            isKept: false,
            onToggleSelection: {},
            onOpen: {},
            onEdit: {},
            onRemove: {}
        ) {
            EmptyView()
        }
    }
    .listStyle(.insetGrouped)
}

#Preview("Grid cell") {
    FavoriteGridCell(
        favorite: .preview,
        isSelecting: false,
        isSelected: false,
        isKept: false,
        onToggleSelection: {},
        onOpen: {}
    ) {
        EmptyView()
    }
    .frame(width: 120)
    .padding()
}
