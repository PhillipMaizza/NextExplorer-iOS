import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

struct SharesLoad: Hashable {
    let isOpen: Bool
    let revision: Int
}

struct BrowseInspector<More: View>: ViewModifier {
    let screen: StoreOf<BrowseFeature>
    let versions: StoreOf<VersionsFeature>
    let onOpen: (FileItem) -> Void
    let onShare: (FileItem) -> Void
    @ViewBuilder let more: (FileItem) -> More

    func body(content: Content) -> some View {
        content
            .inspectorPane(
                isOpen: screen.isInspectorOpen,
                onOpen: screen.directoryPath.isEmpty && !screen.isSearching
                    ? nil
                    : { screen.send(.infoSelectionButtonTapped) },
                onClose: { screen.send(.inspector(.infoDismissed)) }
            ) {
                if let item = screen.infoItem {
                    inspector(item)
                } else if screen.isInfoShowingSelection {
                    SelectionInspector(store: screen)
                } else if screen.isInfoAwaitingResult {
                    SearchInspectorPlaceholder()
                }
            }
            .task(id: SharesLoad(isOpen: screen.infoItem != nil, revision: screen.shareLinksRevision)) {
                screen.send(.inspector(.sharedLinksRequested))
            }
    }

    private func inspector(_ item: FileItem) -> some View {
        let hit = screen.inspectedSearchResult
        return FileInspector(
            item: item,
            metadata: screen.infoMetadata,
            usage: screen.infoUsage,
            errorMessage: screen.infoErrorMessage,
            serverURL: screen.serverURL,
            permissions: screen.infoPermissions,
            isEditingPermissions: screen.permissions != nil,
            onLoadPermissions: { screen.send(.inspector(.infoPermissionsRequested)) },
            onEditPermissions: screen.state.actions(for: item).canEditPermissions
                ? { screen.send(.permissionsButtonTapped(item)) }
                : nil,
            isFavorite: item.isDirectory ? screen.favoritePaths.contains(item.id) : nil,
            onToggleFavorite: { screen.send(.favoriteToggleButtonTapped(item)) },
            isFavoriteToggleEnabled: screen.hasLoadedFavorites,
            shares: screen.infoSharedLinks,
            onShare: screen.state.actions(for: item).canShare ? { onShare(item) } : nil,
            onCopy: screen.state.actions(for: item).canCopy ? { screen.send(.copyButtonTapped(item)) } : nil,
            onOpen: open(item, hit: hit),
            searchHit: hit,
            onShowInFolder: hit.map { hit in { screen.send(.searchResultEnclosingFolderButtonTapped(hit)) } },
            onRetry: {
                screen.send(hit.map(BrowseFeature.Action.searchResultInspected) ?? .inspector(.infoButtonTapped(item)))
            },
            shouldShowThumbnails: screen.preferences.shouldShowThumbnails,
            showsMore: (screen.items[id: item.id] != nil || item.id == screen.directoryPath)
                && !screen.state.inspectorMoreRows(for: item).isEmpty,
            title: item.id == screen.directoryPath ? screen.title : nil,
            rename: screen.renameSurface == .inspector
                ? InspectorRename(
                    onCommit: { screen.send(.renameConfirmed($0)) },
                    onCancel: { screen.send(.renameCancelled) }
                )
                : nil,
            folderTitle: folderTitle(of: item),
            canSaveVersionCopy: screen.canCreateFileHere,
            versions: versions,
            more: { more(item) }
        )
    }

    private func folderTitle(of item: FileItem) -> String? {
        let parent = InspectorLocation.parent(of: item)
        if !parent.isEmpty, parent == screen.directoryPath {
            return screen.title
        }
        if let shareName = screen.shareName, !parent.isEmpty, PersonalSpace.receivedShareRoot(of: parent) == parent {
            return shareName
        }
        return PersonalSpace.receivedShareRoot(of: item.id) == item.id ? L10n.Shared.sharedWithMe : nil
    }

    private func open(_ item: FileItem, hit: SearchResultItem?) -> (() -> Void)? {
        if let hit {
            return { screen.send(.searchResultButtonTapped(hit)) }
        }
        return item.id == screen.directoryPath ? nil : { onOpen(item) }
    }
}
