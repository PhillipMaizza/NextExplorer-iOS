import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import Localization
import SwiftUI

private struct SharesLoad: Hashable {
    let isOpen: Bool
    let revision: Int
}

struct BrowseInspector<More: View>: ViewModifier {
    let screen: StoreOf<BrowseFeature>
    let versions: VersionsModel
    let onOpen: (FileItem) -> Void
    let onShare: (FileItem) -> Void
    @ViewBuilder let more: (FileItem) -> More

    @State private var sharedLinks: [Share]?

    func body(content: Content) -> some View {
        content
            .inspectorPane(
                isOpen: screen.isInspectorOpen,
                onOpen: screen.directoryPath.isEmpty && !screen.isSearching
                    ? nil
                    : { screen.send(.infoSelectionTapped) },
                onClose: { screen.send(.infoDismissed) }
            ) {
                if let item = screen.infoItem {
                    inspector(item)
                } else if screen.isInfoShowingSelection {
                    SelectionInspector(store: screen) { screen.send(.infoDismissed) }
                } else if screen.isInfoAwaitingResult {
                    SearchInspectorPlaceholder { screen.send(.infoDismissed) }
                }
            }
            .modifier(InspectorSharedLinks(
                isOpen: screen.infoItem != nil,
                serverURL: screen.serverURL,
                links: $sharedLinks
            ))
    }

    private func inspector(_ item: FileItem) -> some View {
        let hit = screen.inspectedSearchResult
        return FileInspector(
            item: item,
            metadata: screen.infoMetadata,
            usage: screen.infoUsage,
            errorMessage: screen.infoErrorMessage,
            serverURL: screen.serverURL,
            isEditingPermissions: screen.permissions != nil,
            onEditPermissions: screen.state.actions(for: item).canEditPermissions
                ? { screen.send(.permissionsTapped(item)) }
                : nil,
            isFavorite: item.isDirectory ? screen.favoritePaths.contains(item.id) : nil,
            onToggleFavorite: { screen.send(.favoriteToggleButtonTapped(item)) },
            isFavoriteToggleEnabled: screen.hasLoadedFavorites,
            shares: ReceivedShareSpace.shareRoot(of: item.id) == nil
                ? InspectorSharedLinks.links(sharedLinks, for: item)
                : nil,
            onShare: screen.state.actions(for: item).canShare ? { onShare(item) } : nil,
            onOpen: open(item, hit: hit),
            searchHit: hit,
            onShowInFolder: hit.map { hit in { screen.send(.searchResultEnclosingFolderTapped(hit)) } },
            onRetry: { screen.send(hit.map(BrowseFeature.Action.searchResultInspected) ?? .infoTapped(item)) },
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
            onClose: { screen.send(.infoDismissed) },
            more: { more(item) }
        )
    }

    private func folderTitle(of item: FileItem) -> String? {
        let parent = InspectorLocation.parent(of: item)
        if !parent.isEmpty, parent == screen.directoryPath {
            return screen.title
        }
        if let shareName = screen.shareName, !parent.isEmpty, ReceivedShareSpace.shareRoot(of: parent) == parent {
            return shareName
        }
        return ReceivedShareSpace.shareRoot(of: item.id) == item.id ? L10n.Shared.sharedWithMe : nil
    }

    private func open(_ item: FileItem, hit: SearchResultItem?) -> (() -> Void)? {
        if let hit {
            return { screen.send(.searchResultTapped(hit)) }
        }
        return item.id == screen.directoryPath ? nil : { onOpen(item) }
    }
}

struct InspectorSharedLinks: ViewModifier {
    let isOpen: Bool
    let serverURL: URL
    @Binding var links: [Share]?

    @Dependency(\.filesClient) private var filesClient
    @Shared(.inMemory(SharedFeature.revisionKey)) private var shareLinksRevision = 0

    func body(content: Content) -> some View {
        content.task(id: SharesLoad(isOpen: isOpen, revision: shareLinksRevision)) {
            guard isOpen else { return }
            let loaded = try? await filesClient.mySharedLinks(serverURL)
            guard !Task.isCancelled else { return }
            links = loaded
        }
    }

    static func links(_ all: [Share]?, for item: FileItem) -> [Share]? {
        let path = item.id.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return all?.filter { $0.browsePath == path }
    }
}
