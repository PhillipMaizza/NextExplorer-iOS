import ComposableArchitecture
import CoreModels
import DesignSystem
import Localization
import SwiftUI

/// Inside a deleted folder: its entries, a way back up, and restore for chosen entries or the
/// whole folder. Used on iPhone, iPad and the Mac.
struct TrashFolderView: View {
    @Bindable var store: StoreOf<TrashFolderFeature>
    @Environment(\.dismiss) private var dismiss
    @Dependency(\.date) private var date
    @Dependency(\.calendar) private var calendar
    #if os(iOS)
        @Environment(\.isRegularLayout) private var isRegularLayout
    #endif

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .backgroundGradient()
        #if os(macOS)
            .safeAreaInset(edge: .top, spacing: .zero) { paneHeader }
            .navigationBarBackButtonHidden()
        #else
            .safeAreaInset(edge: .top, spacing: .zero) {
                if isRegularLayout {
                    paneHeader
                }
            }
            .navigationTitle(store.title)
            .toolbar {
                if !isRegularLayout {
                    toolbar
                }
            }
            .modifier(PadTrashFolderChrome(store: store))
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
            removal: TrashRowText.removal(store.item, now: date.now, calendar: calendar),
            isBusy: store.restore.isRestoring,
            onRestore: store.openedEntry.map { entry in { store.send(.restoreTapped([entry])) } },
            onCrumbTapped: { crumb in
                store.send(.textDismissed)
                if crumb == Self.trashListCrumb {
                    dismiss()
                } else {
                    store.send(.crumbTapped(path: crumb.path))
                }
            }
        )
        .paneContentInset()
    }

    private var content: some View {
        TrashPhaseContent(phase: store.phase, isEmpty: store.entries.isEmpty, onRetry: { store.send(.retryTapped) }) {
            EmptyGuide(title: L10n.Trash.folderEmpty) {
                EmptyGuideTile(icon: IconKit.folder)
            } detail: {
                EmptyGuideBullet(icon: IconKit.restore, text: L10n.EmptyGuide.trashRestore)
                EmptyGuideBullet(icon: IconKit.link, text: L10n.EmptyGuide.trashShareLinks)
                Button(L10n.Trash.restoreFolder) { store.send(.restoreFolderTapped) }
                    .buttonStyle(.regularDS(.primary))
                    .disabled(store.restore.isRestoring)
                    .padding(.top, .space8)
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
                onTap: { store.send(.entryTapped(entry)) }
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
                    Button { store.send(.restoreTapped([entry])) } label: {
                        IconKit.restore
                    }
                    .tint(.accent)
                    .accessibilityLabel(L10n.Trash.restore)
                }
            } contextMenu: {
                if !store.isSelecting {
                    Button { store.send(.restoreTapped([entry])) } label: {
                        Label { Text(L10n.Trash.restore) } icon: { IconKit.restore }
                    }
                    Button { store.send(.restoreToTapped([entry])) } label: {
                        Label { Text(L10n.Trash.restoreTo) } icon: { IconKit.restoreTo }
                    }
                }
            }
            .disabled(store.restore.isRestoring)
            .accessibilityAction(named: L10n.Trash.restore) { store.send(.restoreTapped([entry])) }
        }
    #endif

    private static let trashListCrumb = PathCrumb(title: L10n.Trash.title, path: "/")

    private var paneHeader: some View {
        PaneHeader(
            title: store.title,
            crumbs: [Self.trashListCrumb] + store.crumbs,
            onCrumbTapped: { crumb in
                if crumb == Self.trashListCrumb {
                    dismiss()
                } else {
                    store.send(.crumbTapped(path: crumb.path))
                }
            },
            inset: PaneInset.sectionHeader,
            bottom: PaneInset.listGap
        ) {
            if !store.entries.isEmpty {
                Button(L10n.Trash.restoreFolder) { store.send(.restoreFolderTapped) }
                    .buttonStyle(.regularDS(.secondary))
                    .disabled(store.restore.isRestoring)
            }
        }
    }

    #if os(iOS)
        @ToolbarContentBuilder
        private var toolbar: some ToolbarContent {
            if store.canGoUp {
                ToolbarItem(placement: .navigation) {
                    Button { store.send(.upTapped) } label: {
                        Label { Text(L10n.Common.back) } icon: { IconKit.levelUp }
                    }
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(store.isSelecting ? L10n.Common.done : L10n.Common.select) {
                        store.send(.selectModeToggled)
                    }
                    .disabled(store.entries.isEmpty)
                    Button { store.send(.restoreFolderTapped) } label: {
                        Label { Text(L10n.Trash.restoreFolder) } icon: { IconKit.restore }
                    }
                } label: {
                    IconKit.moreOptions
                }
                .accessibilityLabel(L10n.Common.edit)
                .disabled(store.restore.isRestoring)
            }
            if store.isSelecting {
                TrashSelectionToolbar(
                    isDisabled: store.selectedNames.isEmpty || store.restore.isRestoring,
                    onRestore: { store.send(.restoreTapped(store.selectedEntries)) },
                    onRestoreTo: { store.send(.restoreToTapped(store.selectedEntries)) },
                    onDelete: nil
                )
            }
        }
    #endif

    private var textBinding: Binding<Bool> {
        Binding(get: { store.text.isPresented }, set: {
            if !$0 {
                store.send(.textDismissed)
            }
        })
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
