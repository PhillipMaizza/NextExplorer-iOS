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
                ) {
                    Button(L10n.Offline.chooseFiles) { store.send(.chooseFilesButtonTapped) }
                        .buttonStyle(.ds(.primary, width: .full))
                }
            } else {
                DSGroupedList {
                    Section {
                        ForEach(Array(store.usages.enumerated()), id: \.element.id) { index, usage in
                            OfflineManageRow(
                                usage: usage,
                                isFirst: index == 0,
                                isLast: index == store.usages.count - 1,
                                actions: OfflinePinnedActions(onRemove: { path in
                                    store.send(.removeButtonTapped(path: path), animation: DSMotion.listDiff)
                                })
                            )
                        }
                    } footer: {
                        if let totalBytes = store.totalBytes {
                            Text(L10n.Offline.available(FileSizeFormat.string(totalBytes)))
                                .type(.body3(.regular), style: .tertiary)
                                .listFooterEdge()
                        }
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
    let actions: OfflinePinnedActions

    private var subtitle: String {
        let size = usage.sizeBytes.map(FileSizeFormat.string) ?? L10n.Common.loading
        let parent = usage.parentPath
        let parts = [syncState.title, size, parent.isEmpty ? nil : PersonalSpace.trail(parent)].compactMap(\.self)
        return parts.joined(separator: InspectorMetrics.separator)
    }

    private var removeButton: some View {
        // No destructive role: it animates the row away on swipe, before the confirmation is answered.
        Button { actions.onRemove(usage.root.path) } label: {
            Label { Text(OfflineBulkAction.remove.title) } icon: { OfflineBulkAction.remove.icon }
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
                customIcon: favorite.map { FavoriteIcon.rowSymbol(for: $0.icon) },
                customIconTint: favorite.flatMap { FavoriteColor.resolve($0.color) },
                isCustomIconFilled: favorite.map { FavoriteIcon.isFilled($0.icon) } ?? false,
                matchedSource: matchedSource
            )
        } trailingSwipe: {
            if !isSelecting {
                removeButton
            }
        } contextMenu: {
            if !isSelecting {
                OfflinePinnedMenu(root: usage.root, actions: actions)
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
