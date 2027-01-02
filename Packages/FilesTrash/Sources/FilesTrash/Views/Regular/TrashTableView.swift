import ComposableArchitecture
import CoreModels
import DesignSystem
import FilesSupport
import Localization
import NXTSwiftUI
import SwiftUI

private typealias Metrics = TrashColumnMetrics

/// The trash as the Mac sidebar's Trash section: a table like Browse's, with the item actions on
/// right click, double click to look inside a folder or read a text file, and Empty Trash.
public struct TrashTableView: View {
    @Bindable var store: StoreOf<TrashFeature>
    @State private var selection: Set<TrashItem.ID> = []
    @FocusState private var isFocused: Bool
    @State private var width = CGFloat.infinity

    public init(store: StoreOf<TrashFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .toolbarRefresh(onRefresh: { await store.send(.refreshPulled).finish() }, onFinished: {})
                .paneSearch(
                    store.items.isEmpty && store.searchQuery.isEmpty && !isLoadingFirstTime
                        ? nil
                        : $store.searchQuery.sending(\.searchQueryChanged),
                    prompt: L10n.Trash.searchPrompt
                )
                .safeAreaInset(edge: .top, spacing: .zero) {
                    if let failure = store.refreshFailure {
                        FailureBanner(title: failure.title, detail: failure.reason, inset: PaneInset.sectionHeader) {
                            store.send(.refreshPulled)
                        }
                    }
                }
                .safeAreaInset(edge: .top, spacing: .zero) {
                    PaneHeader(
                        title: store.isSelecting
                            ? SelectionTitle.text(count: store.selectedIDs.count)
                            : L10n.Trash.title,
                        subtitle: store.isSelecting
                            ? SelectionTitle.subtitle(count: store.selectedIDs.count, of: store.items.count)
                            : subtitle,
                        inset: PaneInset.sectionHeader,
                        bottom: PaneInset.listGap
                    ) {
                        Button(role: .destructive) { store.send(.emptyTrashButtonTapped) } label: {
                            Label { Text(L10n.Trash.emptyTrash) } icon: { MenuIcon.delete.image }
                        }
                        .buttonStyle(.ds(.secondary))
                        .disabled(store.items.isEmpty || store.isBusy || store.isSelecting)
                    }
                    .environment(\.paneSubtitleRedaction, isLoadingFirstTime ? .placeholder : [])
                }
                .paneContentInset()
            #if os(iOS)
                .modifier(PadTrashChrome(store: store))
            #endif
                .navigationDestination(item: $store.scope(state: \.folder, action: \.folder)) { folderStore in
                    TrashFolderView(store: folderStore)
                        .paneContentInset()
                }
                .navigationDestination(isPresented: textBinding) { textPage }
        }
        .instantPushOnMac(depth: store.navigationDepth)
        .task { store.send(.task) }
        .modifier(TrashRestorePrompts(
            store: store.scope(state: \.restore, action: \.restore),
            screenNotice: store.notice
        ))
        .dsAlert(isPresented: confirmationBinding) {
            TrashConfirmation.alert(
                store.confirmation,
                isRunning: store.confirmPhase.isRunning,
                onConfirm: { store.send(.confirmationConfirmed) },
                onDismiss: { store.send(.confirmationDismissed) }
            )
        }
    }

    private var textPage: some View {
        let item = store.text.opened.flatMap { store.items[id: $0.itemID] }
        return TrashTextPage(
            state: store.text,
            crumbs: [PathCrumb(title: L10n.Trash.title, path: "/")],
            removal: item.flatMap { TrashRowText.removal($0, now: store.now, calendar: store.calendar) },
            isBusy: store.isBusy,
            onRestore: item.map { item in { store.send(.restoreButtonTapped([item])) } },
            onDelete: item.map { item in { store.send(.deletePermanentlyButtonTapped([item])) } },
            onCrumbTapped: { _ in store.send(.textDismissed) }
        )
        .paneContentInset()
    }

    private var isLoadingFirstTime: Bool {
        !store.phase.hasLoaded && store.phase.errorMessage == nil && store.items.isEmpty
    }

    private var subtitle: String? {
        if isLoadingFirstTime {
            return SkeletonEntry.text(Metrics.subtitleSkeletonLength)
        }
        return footnote.isEmpty || isGuideShown ? nil : footnote
    }

    /// How long items stay, or that the trash is off, under the window title.
    private var footnote: String {
        guard store.isEnabled else { return L10n.Trash.disabledNotice }
        return store.retentionDays.map { L10n.Trash.subtitle($0) } ?? ""
    }

    private var isGuideShown: Bool {
        store.isEnabled && store.phase == .loaded && store.items.isEmpty
    }

    @ViewBuilder
    private var emptyGuide: some View {
        if store.isEnabled {
            #if os(macOS)
                Color.clear.macEmptyGuide(.trash(retentionDays: store.retentionDays))
            #else
                ListGuideView(guide: .trash(retentionDays: store.retentionDays))
                    .padding(.space16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            #endif
        } else {
            EmptyStateView(icon: MenuIcon.delete.image, message: L10n.Trash.emptyState)
        }
    }

    private var content: some View {
        TrashPhaseContent(
            phase: store.phase,
            isEmpty: store.items.isEmpty,
            searchMiss: store.searchMiss,
            skeleton: .table,
            failureDetails: store.failureDetails,
            onFailureDetailsTapped: { store.send(.failureDetailsButtonTapped) },
            onRetry: { store.send(.retryButtonTapped) }
        ) {
            emptyGuide
        } loaded: {
            table
        }
    }

    private var table: some View {
        #if os(macOS)
            macTable
        #else
            TrashPadTable(store: store, width: $width)
        #endif
    }

    private func cell(_ column: TrashSortOption, _ item: TrashItem) -> TrashCell {
        TrashCell(column: column, item: item, now: store.now, calendar: store.calendar)
    }

    #if os(macOS)
        private var macTable: some View {
            let columns = TrashSortOption.fit(width: width, sortedBy: store.sortOption)
            let shown = store.displayedItems
            return Table(shown, selection: $selection, sortOrder: sortOrder) {
                TableColumn(L10n.Sort.name, value: \.name) { item in
                    cell(.name, item)
                        .boardTableCell()
                        .rowTag(item.id)
                }
                .width(min: Metrics.nameColumnMinWidth)
                if columns.shows(.location) {
                    TableColumn(L10n.Trash.columnOriginalLocation, value: \.sortLocation) { cell(.location, $0) }
                        .width(min: Metrics.locationColumnMinWidth)
                }
                if columns.shows(.deletedBy) {
                    TableColumn(L10n.Trash.columnDeletedBy, value: \.sortDeletedBy) { cell(.deletedBy, $0) }
                        .width(min: Metrics.deletedByColumnWidth)
                }
                if columns.shows(.deletedOn) {
                    TableColumn(L10n.Trash.columnDeletedOn, value: \.sortDeletedAt) { cell(.deletedOn, $0) }
                        .width(Metrics.dateColumnWidth)
                }
                if columns.shows(.removed) {
                    TableColumn(L10n.Trash.columnDaysLeft, value: \.sortExpiresAt) { cell(.removed, $0) }
                        .width(Metrics.removedColumnWidth)
                }
                if columns.shows(.size) {
                    TableColumn(L10n.Sort.size, value: \.sortSize) { cell(.size, $0) }
                        .width(Metrics.sizeColumnWidth)
                }
            }
            .tableContextMenu(selection: selection) { ids in
                menu(for: ids)
            } primaryAction: { ids in
                open(ids)
            }
            .openShortcut(isEnabled: isFocused) { open(selection) }
            #if os(macOS)
                .onDeleteCommand { store.send(.deletePermanentlyButtonTapped(items(selection))) }
            #endif
                .boardTable()
                .measuredTableWidth($width)
                .backgroundGradient()
                .clipped()
                .focusedWhenOnTop($isFocused)
                .disabled(store.isBusy)
                .onChange(of: shown.map(\.id)) { _, ids in selection.formIntersection(ids) }
        }

        /// The store owns the sort; the table renders it and reports header clicks.
        private var sortOrder: Binding<[KeyPathComparator<TrashItem>]> {
            Binding(
                get: {
                    let order = store.sortDirection.sortOrder
                    return switch store.sortOption {
                    case .name: [KeyPathComparator(\.name, order: order)]
                    case .size: [KeyPathComparator(\.sortSize, order: order)]
                    case .deletedOn: [KeyPathComparator(\.sortDeletedAt, order: order)]
                    case .location: [KeyPathComparator(\.sortLocation, order: order)]
                    case .deletedBy: [KeyPathComparator(\.sortDeletedBy, order: order)]
                    case .removed: [KeyPathComparator(\.sortExpiresAt, order: order)]
                    }
                },
                set: { newValue in
                    guard let first = newValue.first else { return }
                    let option: TrashSortOption = switch first.keyPath {
                    case \TrashItem.sortSize: .size
                    case \TrashItem.sortDeletedAt: .deletedOn
                    case \TrashItem.sortLocation: .location
                    case \TrashItem.sortDeletedBy: .deletedBy
                    case \TrashItem.sortExpiresAt: .removed
                    default: .name
                    }
                    store.send(.sortChanged(option, SortDirection(first.order)))
                }
            )
        }

        @ViewBuilder
        private func menu(for ids: Set<TrashItem.ID>) -> some View {
            let picked = items(ids)
            if picked.count == 1, let item = picked.first {
                TrashItemMenu(item: item, store: store)
            } else if !picked.isEmpty {
                Button { store.send(.restoreButtonTapped(picked)) } label: {
                    Label { Text(L10n.Trash.restore) } icon: { MenuIcon.restore.image }
                }
                Button { store.send(.restoreToButtonTapped(picked)) } label: {
                    Label { Text(L10n.Trash.restoreTo) } icon: { MenuIcon.restoreTo.image }
                }
                Divider()
                RemovableMenuButton(title: L10n.Trash.deletePermanently, icon: MenuIcon.delete.image, isRemoval: true) {
                    store.send(.deletePermanentlyButtonTapped(picked))
                }
            }
        }

        private func open(_ ids: Set<TrashItem.ID>) {
            if ids.count == 1, let id = ids.first, let item = store.items[id: id] {
                store.send(.itemButtonTapped(item))
            }
        }

        private func items(_ ids: Set<TrashItem.ID>) -> [TrashItem] {
            store.unsortedMatches.filter { ids.contains($0.id) }
        }
    #endif

    private var confirmationBinding: Binding<Bool> {
        .shown(store.confirmPhase != .idle)
    }

    private var textBinding: Binding<Bool> {
        .shown(store.text.isPresented, onDismiss: { store.send(.textDismissed) })
    }
}

#Preview("Trash") {
    TrashTableView(store: TrashPreviewData.trash())
        .frame(width: 900, height: 400)
}

#Preview("Trash, dark") {
    TrashTableView(store: TrashPreviewData.trash())
        .frame(width: 900, height: 400)
        .preferredColorScheme(.dark)
}

#Preview("Empty") {
    TrashTableView(store: TrashPreviewData.trash { $0.items = [] })
    #if os(macOS)
        .macEmptyGuideOverlay()
    #endif
        .frame(width: 900, height: 400)
}

#Preview("Switched off") {
    TrashTableView(store: TrashPreviewData.trash { $0.isEnabled = false })
        .frame(width: 900, height: 400)
}

#Preview("Failed") {
    TrashTableView(store: TrashPreviewData.trash {
        $0.items = []
        $0.phase = .failed(L10n.Trash.loadFailed)
    })
    .frame(width: 900, height: 400)
}
