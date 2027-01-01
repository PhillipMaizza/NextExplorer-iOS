import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

/// Inside a deleted folder: its entries, a way back up, and restore for chosen entries or the
/// whole folder. Used on iPhone, iPad and the Mac.
struct TrashFolderView: View {
    @Bindable var store: StoreOf<TrashFolderFeature>
    @Environment(\.dismiss) private var dismiss
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .backgroundGradient(bottomEdge: .faded)
        #if os(macOS)
            .safeAreaInset(edge: .top, spacing: .zero) { paneHeader }
            .navigationBarBackButtonHidden()
        #else
            .safeAreaInset(edge: .top, spacing: .zero) {
                if isRegularLayout {
                    paneHeader
                } else {
                    PinnedTitleSearchHeader(
                        title: store.title,
                        selectionTitle: store.isSelecting
                            ? SelectionTitle.text(count: store.selectedNames.count)
                            : nil,
                        searchText: .constant(""),
                        shouldShowSearchField: false
                    )
                }
            }
            .navigationTitle(isRegularLayout ? store.title : "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isRegularLayout {
                    toolbar
                }
            }
            .modifier(PadTrashFolderChrome(store: store))
            .transferRingToolbar(isShown: isRegularLayout)
        #endif
            // Its own: the trash list's chrome above it would show or hide these circles with the list's.
            .selectModeChrome(isSelecting: store.isSelecting)
            .task { store.send(.task) }
            .modifier(TrashRestorePrompts(
                store: store.scope(state: \.restore, action: \.restore),
                screenNotice: store.notice
            ))
        #if os(macOS)
            .navigationDestination(isPresented: textBinding) { textPage }
        #else
            .selectionPanel(selectionPanelActions)
            .navigationDestination(isPresented: isRegularLayout ? textBinding : .constant(false)) { textPage }
            .sheet(isPresented: isRegularLayout ? .constant(false) : textBinding) {
                TrashTextSheet(state: store.text) { store.send(.textDismissed) }
            }
        #endif
    }

    private var textPage: some View {
        TrashTextPage(
            state: store.text,
            crumbs: [Self.trashListCrumb] + store.crumbs,
            removal: TrashRowText.removal(store.item, now: store.now, calendar: store.calendar),
            isBusy: store.restore.isRestoring,
            onRestore: store.openedEntry.map { entry in { store.send(.restoreButtonTapped([entry])) } },
            onCrumbTapped: { crumb in
                store.send(.textDismissed)
                if crumb == Self.trashListCrumb {
                    dismiss()
                } else {
                    store.send(.crumbButtonTapped(path: crumb.path))
                }
            }
        )
        .paneContentInset()
    }

    private var content: some View {
        TrashPhaseContent(
            phase: store.phase,
            isEmpty: store.entries.isEmpty,
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onRetry: { store.send(.retryButtonTapped) }
        ) {
            EmptyGuide(title: L10n.Trash.folderEmpty) {
                EmptyGuideTile(icon: IconKit.folder)
            } detail: {
                #if os(macOS)
                    EmptyGuideBullet(icon: IconKit.restore, text: L10n.EmptyGuide.trashRestore)
                    EmptyGuideBullet(icon: IconKit.link, text: L10n.EmptyGuide.trashShareLinks)
                #else
                    GuideBody([L10n.EmptyGuide.trashRestore, L10n.EmptyGuide.trashShareLinks].joined(separator: " "))
                #endif
            } actions: {
                Button(L10n.Trash.restoreFolder) { store.send(.restoreFolderButtonTapped) }
                    .buttonStyle(.ds(.primary))
                    .disabled(store.restore.isRestoring)
            }
        } loaded: {
            #if os(macOS)
                TrashFolderTable(store: store)
            #elseif os(iOS)
                let entries = store.entries
                if isRegularLayout {
                    TrashFolderTable(store: store)
                } else {
                    DSGroupedList {
                        ForEach(entries) { entry in
                            row(entry, isFirst: entry.id == entries.first?.id, isLast: entry.id == entries.last?.id)
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            #endif
        }
    }

    #if os(iOS)
        private func row(_ entry: TrashEntry, isFirst: Bool, isLast: Bool) -> some View {
            SelectableListRow(
                selectionID: entry.id,
                isSelecting: store.isSelecting,
                isSelected: store.selectedNames.contains(entry.id),
                isFirst: isFirst,
                isLast: isLast,
                onTap: { store.send(.entryButtonTapped(entry)) }
            ) {
                FileRowView(
                    name: entry.name,
                    isDirectory: entry.isDirectory,
                    subtitle: entry.shareCount > 0 ? L10n.Trash.sharesBadge : nil,
                    kind: TrashRowText.kind(entry.name, isDirectory: entry.isDirectory),
                    dateModified: entry.modifiedAt,
                    size: entry.size
                )
            } trailingSwipe: {
                if !store.isSelecting {
                    Button { store.send(.restoreButtonTapped([entry])) } label: {
                        IconKit.restore
                    }
                    .tint(.accent)
                    .accessibilityLabel(L10n.Trash.restore)
                }
            } contextMenu: {
                if !store.isSelecting {
                    MenuAction(L10n.Trash.restore, IconKit.restore) { store.send(.restoreButtonTapped([entry])) }
                    MenuAction(L10n.Trash.restoreTo, IconKit.restoreTo) { store.send(.restoreToButtonTapped([entry])) }
                }
            }
            .disabled(store.restore.isRestoring)
            .accessibilityAction(named: L10n.Trash.restore) { store.send(.restoreButtonTapped([entry])) }
        }
    #endif

    private static var trashListCrumb: PathCrumb { PathCrumb(title: L10n.Trash.title, path: "/") }

    private var paneHeader: some View {
        PaneHeader(
            title: store.title,
            crumbs: [Self.trashListCrumb] + store.crumbs,
            onCrumbTapped: { crumb in
                if crumb == Self.trashListCrumb {
                    dismiss()
                } else {
                    store.send(.crumbButtonTapped(path: crumb.path))
                }
            },
            inset: PaneInset.sectionHeader,
            bottom: PaneInset.listGap
        ) {
            if !store.entries.isEmpty {
                Button(L10n.Trash.restoreFolder) { store.send(.restoreFolderButtonTapped) }
                    .buttonStyle(.ds(.secondary))
                    .disabled(store.restore.isRestoring)
            }
        }
    }

    #if os(iOS)
        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            if store.canGoUp, !store.isSelecting {
                ToolbarItem(placement: .navigation) {
                    Button { store.send(.upButtonTapped) } label: {
                        Label { Text(L10n.Common.back) } icon: { IconKit.levelUp }
                    }
                    .tint(Color.primaryDS)
                }
            }
            selectSortToolbar(
                SelectSortState(
                    isSelecting: store.isSelecting,
                    isAllSelected: store.isAllSelected,
                    menuItems: store.entries.isEmpty || store.restore.isRestoring ? [] : .select
                ),
                actions: SelectSortActions(
                    toggleSelectMode: { store.send(.selectModeToggled) },
                    toggleSelectAll: { store.send(.selectAllButtonTapped) }
                ),
                extraMenuItems: {
                    MenuAction(L10n.Trash.restoreFolder, IconKit.restore) { store.send(.restoreFolderButtonTapped) }
                }
            ) {}
        }
    #endif

    #if os(iOS)
        private var selectionPanelActions: [DSPanelAction] {
            guard store.isSelecting, !store.selectedNames.isEmpty else { return [] }
            return TrashSelectionPanel.actions(
                isEnabled: !store.restore.isRestoring,
                canRestore: true,
                onRestore: { store.send(.restoreButtonTapped(store.selectedEntries)) },
                onRestoreTo: { store.send(.restoreToButtonTapped(store.selectedEntries)) },
                onDelete: nil
            )
        }
    #endif

    private var textBinding: Binding<Bool> {
        .shown(store.text.isPresented, onDismiss: { store.send(.textDismissed) })
    }
}

#Preview("Entries") {
    NavigationStack { TrashFolderView(store: TrashPreviewData.folder()) }
}

#Preview("Entries, dark, large type") {
    NavigationStack { TrashFolderView(store: TrashPreviewData.folder()) }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility3)
}

#Preview("Subfolder, selecting") {
    NavigationStack {
        TrashFolderView(store: TrashPreviewData.folder {
            $0.path = "Summer"
            $0.mode = .selecting
            $0.selectedNames = [SampleName.beachJPG]
        })
    }
}

#Preview("Empty folder") {
    NavigationStack { TrashFolderView(store: TrashPreviewData.folder { $0.entries = [] }) }
}

#Preview("Loading") {
    NavigationStack { TrashFolderView(store: TrashPreviewData.folder { $0.phase = .loading }) }
}

#Preview("Failed") {
    NavigationStack {
        TrashFolderView(store: TrashPreviewData.folder { $0.phase = .failed(L10n.Trash.folderLoadFailed) })
    }
}
