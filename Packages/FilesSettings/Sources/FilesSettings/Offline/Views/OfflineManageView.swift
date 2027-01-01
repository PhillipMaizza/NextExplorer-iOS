import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesClient
import FilesSupport
import Localization
import SwiftUI

/// The "Manage Offline Files" screen: one row per pinned root with its size and a swipe to remove.
struct OfflineManageView: View {
    @Bindable var store: StoreOf<OfflineManageFeature>

    var body: some View {
        Group {
            if store.isEmpty {
                EmptyCard(
                    icons: EmptyCardIcons(
                        leading: [IconKit.film, IconKit.document],
                        highlighted: IconKit.availableOffline,
                        trailing: [IconKit.photo, IconKit.music]
                    ),
                    title: L10n.Offline.manageEmptyTitle,
                    message: ListGuide.offline.touchInstruction
                )
                .padding(.horizontal, .space16)
            } else {
                DSGroupedList {
                    Section {
                        ForEach(Array(store.usages.enumerated()), id: \.element.id) { index, usage in
                            OfflineManageRow(
                                usage: usage,
                                isFirst: index == 0,
                                isLast: index == store.usages.count - 1
                            ) {
                                store.send(.removeButtonTapped(path: usage.root.path), animation: DSMotion.listDiff)
                            }
                        }
                    } footer: {
                        Text(L10n.Offline.available(FileSizeFormat.string(store.totalBytes)))
                            .type(.body3(.regular), style: .tertiary)
                    }
                    .listRowBackground(Color.backgroundSecondary)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .backgroundGradient(bottomEdge: .faded)
        .navigationTitle(L10n.Offline.manageTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task { store.send(.onAppear) }
        .offlineRemovalAlert(
            store.removal,
            onConfirm: { store.send(.removeConfirmed) },
            onCancel: { store.send(.removeCancelled) }
        )
    }
}

struct OfflineManageRow: View {
    let usage: OfflinePinnedRootUsage
    var isFirst = false
    var isLast = false
    /// Tapping the row opens it; nil where rows only list (Manage Offline Files).
    var onOpen: (() -> Void)?
    var favorite: Favorite?
    var syncState = OfflineSyncState.upToDate
    /// Set where the row can draw its file's thumbnail (the Offline tab), from the kept copy first.
    var serverURL: URL?
    var shouldShowThumbnails = false
    /// The Offline tab's select mode: a tap picks the row, and its swipe and menu step aside.
    var isSelecting = false
    var isSelected = false
    /// Where the row's file grows into its preview from, on the Offline tab.
    var matchedSource: PreviewMatchedSource?
    var onRename: (() -> Void)?
    var launchFolder: LaunchFolderOption?
    let onRemove: () -> Void

    private var subtitle: String {
        let size = FileSizeFormat.string(usage.sizeBytes)
        let parent = usage.parentPath
        let parts = [size, parent.isEmpty ? nil : parent, syncState.title].compactMap(\.self)
        return parts.joined(separator: " \u{2022} ")
    }

    private var removeButton: some View {
        // No destructive role: it animates the row away on swipe, before the confirmation is answered.
        Button(action: onRemove) {
            Label { Text(L10n.Common.remove) } icon: { IconKit.delete }
        }
        .tint(.negative)
    }

    /// The same row as Browse, Favorites and the saved downloads (`FileRowView` in their list shell), so
    /// a pinned favorite folder keeps the icon and color of its favorite and every other row reads alike.
    var body: some View {
        SelectableListRow(
            selectionID: OfflineTabSweepID.pinned(usage.root.path),
            isSelecting: isSelecting,
            isSelected: isSelected,
            isFirst: isFirst,
            isLast: isLast,
            onTap: { onOpen?() }
        ) {
            FileRowView(
                name: usage.displayName,
                isDirectory: usage.root.isDirectory,
                subtitle: subtitle,
                kind: usage.kind,
                thumbnailFile: usage.thumbnailFile,
                serverURL: serverURL,
                shouldShowThumbnails: shouldShowThumbnails,
                customIcon: favorite.map { FavoriteIcon.symbol(for: $0.icon) },
                customIconTint: favorite.flatMap { FavoriteColor.resolve($0.color) },
                isCustomIconFilled: favorite.map { FavoriteIcon.isFilled($0.icon) } ?? false,
                matchedSource: matchedSource,
                isAvailableOffline: true
            )
        } trailingSwipe: {
            if !isSelecting {
                removeButton
            }
        } contextMenu: {
            if !isSelecting {
                if let onRename {
                    RemovableMenuButton(
                        title: L10n.Browse.actionRename,
                        icon: IconKit.rename,
                        isRemoval: false,
                        action: onRename
                    )
                }
                if let launchFolder {
                    RemovableMenuButton(
                        title: LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder).title,
                        icon: LaunchFolderToggle(isLaunchFolder: launchFolder.isLaunchFolder).icon,
                        isRemoval: false,
                        action: launchFolder.onToggle
                    )
                }
                RemovableMenuButton(title: L10n.Common.remove, icon: IconKit.delete, isRemoval: true, action: onRemove)
            }
        }
    }
}

#Preview("Manage") {
    NavigationStack {
        OfflineManageView(
            store: Store(
                initialState: {
                    var state = OfflineManageFeature.State()
                    state.usages = IdentifiedArray(uniqueElements: OfflinePreviewData.pinned)
                    return state
                }()
            ) {
                OfflineManageFeature()
            }
        )
    }
}
